import character;
import kirby;

struct Uniforms
{
   float2 uResolution;
   float uTime;
   int uFacing;
   int uClip;
   float uClipTime;
   float uPitch; // radians, positive == camera above
   float2 _pad;  // keep block multiple of 16 bytes
};

[[vk::binding(0, 3)]]
ParameterBlock<Uniforms> uniforms : register(b0, space3);

struct VertexOutput
{
   float4 position : SV_Position;
   float2 uv : TEXCOORD;
};

struct FragmentOutput
{
   float4 color : SV_Target;
};

static const float gZoom = 1.55;
static const float4 gBackground = float4(0.98, 0.61, 0.76, 1.0);

[shader("fragment")]
FragmentOutput main(VertexOutput input)
{
   FragmentOutput output;

   float2 position = input.uv - 0.5;
   position.y = -position.y;
   position *= gZoom;
   position.y *= uniforms.uResolution.y / uniforms.uResolution.x;

   Canvas canvas = { gBackground, position, uniforms.uResolution };

   Camera camera = cameraFromFacing(uniforms.uFacing, uniforms.uPitch);

   Kirby kirby = Kirby();
   renderCharacter(canvas, kirby, camera, uniforms.uClip, uniforms.uClipTime);

   output.color = canvas.color;
   return output;
}

