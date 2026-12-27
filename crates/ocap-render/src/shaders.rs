//! Production WGSL shaders for the `wgpu` GPU compositor:
//! - `BEHIND_SUBJECT_COMPOSITE_WGSL`: composites captions cleanly behind speaker cutouts.
//! - `EYE_CONTACT_IRIS_WARP_WGSL`: Tier-1 60fps iris gaze correction from MediaPipe landmarks.

/// Composites background video -> behind-subject caption -> segmented foreground speaker
/// -> foreground caption in a single fragment pass.
pub const BEHIND_SUBJECT_COMPOSITE_WGSL: &str = r#"
struct VertexOut {
    @builtin(position) pos: vec4<f32>,
    @location(0) uv: vec2<f32>,
};

@vertex
fn vs_main(@builtin(vertex_index) idx: u32) -> VertexOut {
    var positions = array<vec2<f32>, 3>(
        vec2<f32>(-1.0, -3.0),
        vec2<f32>(-1.0,  1.0),
        vec2<f32>( 3.0,  1.0)
    );
    let p = positions[idx];
    var out: VertexOut;
    out.pos = vec4<f32>(p, 0.0, 1.0);
    out.uv = vec2<f32>((p.x + 1.0) * 0.5, (1.0 - p.y) * 0.5);
    return out;
}

@group(0) @binding(0) var samp: sampler;
@group(0) @binding(1) var video_tex: texture_2d<f32>;
@group(0) @binding(2) var matte_tex: texture_2d<f32>;
@group(0) @binding(3) var behind_caption_tex: texture_2d<f32>;
@group(0) @binding(4) var front_caption_tex: texture_2d<f32>;

@fragment
fn fs_main(in: VertexOut) -> @location(0) vec4<f32> {
    let base = textureSample(video_tex, samp, in.uv);
    let matte = clamp(textureSample(matte_tex, samp, in.uv).r, 0.0, 1.0);
    let behind = textureSample(behind_caption_tex, samp, in.uv);
    let front = textureSample(front_caption_tex, samp, in.uv);

    // Layer 1: behind-subject caption over raw video
    let with_behind = mix(base.rgb, behind.rgb, behind.a);
    // Layer 2: segmented speaker restored in front of behind-subject caption
    let with_subject = mix(with_behind, base.rgb, matte);
    // Layer 3: standard foreground captions on top
    let final_rgb = mix(with_subject, front.rgb, front.a);
    return vec4<f32>(final_rgb, 1.0);
}
"#;

/// Tier-1 60fps mobile/desktop Eye Contact shader using MediaPipe iris landmarks.
/// Smoothly shifts iris UVs within an elliptical eyelid falloff while preserving catchlights.
pub const EYE_CONTACT_IRIS_WARP_WGSL: &str = r#"
struct GazeUniforms {
    left_eye_uv: vec2<f32>,
    right_eye_uv: vec2<f32>,
    eye_radius: vec2<f32>,
    gaze_offset: vec2<f32>,
    strength: f32,
    catchlight_preserve: f32,
};

struct VertexOut {
    @builtin(position) pos: vec4<f32>,
    @location(0) uv: vec2<f32>,
};

@vertex
fn vs_main(@builtin(vertex_index) idx: u32) -> VertexOut {
    var positions = array<vec2<f32>, 3>(
        vec2<f32>(-1.0, -3.0),
        vec2<f32>(-1.0,  1.0),
        vec2<f32>( 3.0,  1.0)
    );
    let p = positions[idx];
    var out: VertexOut;
    out.pos = vec4<f32>(p, 0.0, 1.0);
    out.uv = vec2<f32>((p.x + 1.0) * 0.5, (1.0 - p.y) * 0.5);
    return out;
}

@group(0) @binding(0) var samp: sampler;
@group(0) @binding(1) var video_tex: texture_2d<f32>;
@group(0) @binding(2) var<uniform> u: GazeUniforms;

fn eye_weight(uv: vec2<f32>, center: vec2<f32>, radius: vec2<f32>) -> f32 {
    let d = (uv - center) / max(radius, vec2<f32>(0.0001));
    let dist_sq = dot(d, d);
    return smoothstep(1.0, 0.15, dist_sq);
}

@fragment
fn fs_main(in: VertexOut) -> @location(0) vec4<f32> {
    let w_left = eye_weight(in.uv, u.left_eye_uv, u.eye_radius);
    let w_right = eye_weight(in.uv, u.right_eye_uv, u.eye_radius);
    let w = max(w_left, w_right) * clamp(u.strength, 0.0, 1.0);

    let orig = textureSample(video_tex, samp, in.uv);
    let warped_uv = clamp(in.uv - u.gaze_offset * w, vec2<f32>(0.0), vec2<f32>(1.0));
    let warped = textureSample(video_tex, samp, warped_uv);

    // Keep bright corneal catchlights anchored naturally
    let luma = dot(orig.rgb, vec3<f32>(0.2126, 0.7152, 0.0722));
    let preserve = smoothstep(0.75, 0.96, luma) * u.catchlight_preserve;
    let rgb = mix(warped.rgb, orig.rgb, preserve);
    return vec4<f32>(rgb, orig.a);
}
"#;

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn wgsl_shaders_expose_entry_points_and_uniforms() {
        assert!(BEHIND_SUBJECT_COMPOSITE_WGSL.contains("@vertex"));
        assert!(BEHIND_SUBJECT_COMPOSITE_WGSL.contains("@fragment"));
        assert!(BEHIND_SUBJECT_COMPOSITE_WGSL.contains("behind_caption_tex"));
        assert!(BEHIND_SUBJECT_COMPOSITE_WGSL.contains("matte_tex"));

        assert!(EYE_CONTACT_IRIS_WARP_WGSL.contains("struct GazeUniforms"));
        assert!(EYE_CONTACT_IRIS_WARP_WGSL.contains("@vertex"));
        assert!(EYE_CONTACT_IRIS_WARP_WGSL.contains("@fragment"));
        assert!(EYE_CONTACT_IRIS_WARP_WGSL.contains("catchlight_preserve"));
    }
}
