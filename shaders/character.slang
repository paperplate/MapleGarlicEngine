module character;

import helpers;

// Model space follows left-hand rule:
// +x is right
// +y is down
// +z towards viewer
// Yaw == 0 is facing the viewer

// Yaw == facing * 45 degrees:
// (1, front right)
// (2, right profile)
// (5-7, left side views)

// pitch: positive means camera is above

public static const int gMaxParts = 16;
public static const float gOutlineThickness = 0.015;
public static const float gNoOutline = 0.0;
public static const float Pi = 3.14159265;

public struct Canvas
{
   public float4 color;
   public float2 scenePosition;
   public float2 resolution;

   [mutating]
   public void ellipse(float2 center, float2 radius, float angle, float4 fillColor,
                       float customOutline)
   {
      color = drawShape(color, scenePosition, center, radius, angle, fillColor, customOutline,
                        resolution);
   }

   [mutating]
   public void ellipse(float2 center, float2 radius, float angle, float4 fillColor)
   {
      color = drawShape(color, scenePosition, center, radius, angle, fillColor, gOutlineThickness,
                        resolution);
   }
}

public float3x3 rotateX(float a)
{
   float c = cos(a);
   float s = sin(a);
   return float3x3(1.0, 0.0, 0.0, 0.0, c, -s, 0.0, s, c);
}

public float3x3 rotateY(float a)
{
   float c = cos(a);
   float s = sin(a);
   return float3x3(c, 0.0, s, 0.0, 1.0, 0.0, -s, 0.0, c);
}

public float3x3 rotateZ(float a)
{
   float c = cos(a);
   float s = sin(a);
   return float3x3(c, s, 0.0, -s, c, 0.0, 0.0, 0.0, 1.0);
}

// roll (z), pitch (x), yaw (y)
public float3x3 rotateXYZ(float3 t)
{
   return mul(rotateY(t.y), mul(rotateX(t.x), rotateZ(t.z)));
}

public float3 surfaceDir(float yaw, float pitch)
{
   float cp = cos(pitch);
   return float3(sin(yaw) * cp, -sin(pitch), cos(yaw) * cp);
}

public struct Shape
{
   public static const int Ellipsoid = 0;
}

public struct PartFlag
{
   // Hidden when the part's local +z-axis points away from the camera.
   // For things stuck on the body surface (ex. eyes), oriented so +z is the
   // surface normal.
   public static const int FacesViewer = 1;
}

public struct Part3D
{
   public int shape;
   public float3 position; // model space, relative to character origin
   public float3 radii;    // ellipsoid half-extends along the part's local axes
   public float3 tilt;     // static rotation (x = pitch, y = yaw, z = roll)
   public float3 pivot;    // hinge offser from center (0 == rotate about center)
   public float depthBias; // added to sort depth, fixes overlap pops by hand
   public int flags;
   public float4 color;
   public float outline;
}

public struct CharacterModel
{
   public int partCount;
   public Part3D parts[gMaxParts];

   [mutating]
   public void ellipsoid(int id, float3 position, float3 radii, float3 tilt, float4 color,
                         float outline)
   {
      Part3D p = {};
      p.shape = Shape::Ellipsoid;
      p.position = position;
      p.radii = radii;
      p.tilt = tilt;
      p.color = color;
      p.outline = outline;
      parts[id] = p;
   }

   [mutating]
   public void setPivot(int id, float3 pivot)
   {
      parts[id].pivot = pivot;
   }

   [mutating]
   public void setDepthBias(int id, float bias)
   {
      parts[id].depthBias = bias;
   }

   [mutating]
   public void setFlags(int id, int flags)
   {
      parts[id].flags = flags;
   }

   // Place part on surface of ellipsoid body and orient its +z along the normal.
   // Exact for spheres, approx for stretched ellipsoid
   [mutating]
   public void placeOnSurface(int id, float3 bodyCenter, float3 bodyRadii, float yaw, float pitch)
   {
      parts[id].position = bodyCenter + surfaceDir(yaw, pitch) * bodyRadii;
      parts[id].tilt = float3(pitch, yaw, 0.0);
   }
}

public struct Pose
{
   public float3 offset[gMaxParts];   // added to position
   public float3 rotation[gMaxParts]; // added to tilt
   public float3 scale[gMaxParts];    // multiplies radii
   public float3 root;                // moves whole character
}

public Pose identityPose()
{
   Pose p;
   p.root = float3(0.0, 0.0, 0.0);
   for (int i = 0; i < gMaxParts; ++i)
   {
      p.offset[i] = float3(0.0, 0.0, 0.0);
      p.rotation[i] = float3(0.0, 0.0, 0.0);
      p.scale[i] = float3(1.0, 1.0, 1.0);
   }
   return p;
}

public Pose lerpPose(Pose a, Pose b, float w)
{
   Pose r;
   r.root = lerp(a.root, b.root, w);
   for (int i = 0; i < gMaxParts; ++i)
   {
      r.offset[i] = lerp(a.offset[i], b.offset[i], w);
      r.rotation[i] = lerp(a.rotation[i], b.rotation[i], w);
      r.scale[i] = lerp(a.scale[i], b.scale[i], w);
   }
   return r;
}

public struct Camera
{
   public float yaw;   // radians, character turns by this much
   public float pitch; // radians, positive == camera above
}

public Camera cameraFromFacing(int facing, float pitch)
{
   int dir = ((facing % 8) + 8) % 8;
   Camera c;
   c.yaw = float(dir) * (Pi / 4.0);
   c.pitch = pitch;
   return c;
}

public float3x3 viewMatrix(Camera cam)
{
   return mul(rotateX(-cam.pitch), rotateY(cam.yaw));
}

struct ProjectedPart
{
   float2 center;
   float2 radius; // screen-space semi-axes (x = major)
   float angle;   // in the convention drawShape expects
   float depth;   // larger == closer to viewer
   float4 color;
   float outline;
   bool visible;
}

// Orthographic projection of an ellipsoid is exactly an ellipse.
// With M = view * partRotation and A = (first of two rows of M) * diag(radii),
// the screen ellipse has covariance C = A * transpose(A); its eigenvalues are the
// squared semi-axes, and its eigenvector angle is the major-axis direction.
ProjectedPart projectEllipsoid(Part3D part, float3 offset, float3 rotation, float3 scale,
                               float3 root, float3x3 view)
{
   ProjectedPart o = {};

   float3 radii = part.radii * scale;
   float3x3 R = rotateXYZ(part.tilt + rotation);
   float3 center = part.position + offset + root;

   // Rotate about hinge instead of center
   if (dot(part.pivot, part.pivot) > 0.0)
   {
      center = (center - part.pivot) + mul(R, part.pivot);
   }

   float3 v = mul(view, center);
   float3x3 M = mul(view, R);

   float3 a0 = M[0] * radii;
   float3 a1 = M[1] * radii;
   float c00 = dot(a0, a0);
   float c11 = dot(a1, a1);
   float c01 = dot(a0, a1);

   float mid = 0.5 * (c00 + c11);
   float halfDiff = 0.5 * (c00 - c11);
   float disc = sqrt(halfDiff * halfDiff + c01 * c01);

   o.radius = float2(sqrt(max(mid + disc, 0.0)), sqrt(max(mid - disc, 0.0)));

   // Major-axis angle; undefined for circle where it doesn't matter.
   float2 d = float2(c00 - c11, 2.0 * c01);
   float phi = (dot(d, d) > 1e-12) ? 0.5 * atan2(d.y, d.x) : 0.0;
   o.angle = -phi;

   o.center = v.xy;
   o.depth = v.z + part.depthBias;
   o.color = part.color;
   o.outline = part.outline;

   o.visible = o.radius.x > 0.0;
   if ((part.flags & PartFlag::FacesViewer) != 0)
   {
      o.visible = o.visible && (M[2][2] > 0.0);
   }
   return o;
}

public void drawModel(inout Canvas canvas, CharacterModel model, Pose pose, Camera camera)
{
   float3x3 view = viewMatrix(camera);

   ProjectedPart projectedPart[gMaxParts];
   int order[gMaxParts];
   int n = 0;

   for (int i = 0; i < model.partCount; ++i)
   {
      Part3D part = model.parts[i];

      ProjectedPart pp = {};
      if (part.shape == Shape::Ellipsoid)
      {
         pp = projectEllipsoid(part, pose.offset[i], pose.rotation[i], pose.scale[i], pose.root,
                               view);
      }
      projectedPart[i] = pp;

      if (pp.visible)
      {
         int j = n;
         while (j > 0)
         {
            if (projectedPart[order[j - 1]].depth <= pp.depth)
            {
               break;
            }
            order[j] = order[j - 1];
            --j;
         }
         order[j] = i;
         ++n;
      }
   }

   for (int k = 0; k < n; ++k)
   {
      ProjectedPart p = projectedPart[order[k]];
      canvas.ellipse(p.center, p.radius, p.angle, p.color, p.outline);
   }
}

public interface ICharacter
{
   [mutating]
   void build();                    // static layout
   Pose animate(int clip, float t); // t == seconds since clip started
   CharacterModel getModel();
}

// Single entry point for any character
public void renderCharacter<T : ICharacter>(inout Canvas canvas, inout T character, Camera camera,
                                            int clip, float clipTime)
{
   character.build();
   drawModel(canvas, character.getModel(), character.animate(clip, clipTime), camera);
}

