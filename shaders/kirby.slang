module kirby;

import character;

struct Part
{
   static const int EarR = 0;
   static const int ArmR = 1;
   static const int FootR = 2;
   static const int Body = 3;
   static const int EarL = 4;
   static const int FootL = 5;
   static const int ArmL = 6;
   static const int Trunk = 7;
   static const int EyeL = 8;
   static const int EyeR = 9;
   static const int Count = 10;
}

struct Palette
{
   static const float4 SkyBlue = float4(0.53, 0.81, 0.92, 1.0);
   static const float4 Black = float4(0.1, 0.1, 0.1, 1.0);
}

struct Clip
{
   static const int Idle = 0;
   static const int Walk = 1;
   static const int Jump = 2;
   static const int Strike = 3;
}

public struct Kirby : ICharacter
{
   struct Radii
   {
      static const float3 Body = float3(0.35, 0.35, 0.35);
      static const float3 Ear = float3(0.2, 0.3, 0.1);
      static const float3 Foot = float3(0.15, 0.08, 0.12);
      static const float3 Arm = float3(0.12, 0.08, 0.12);
      static const float3 Trunk = float3(0.06, 0.15, 0.06);
      static const float3 Eye = float3(0.03, 0.08, 0.01);
   }

   float4 bodyColor = Palette::SkyBlue;
   float4 eyeColor = Palette::Black;

   CharacterModel model = {};

   public __init()
   {
      model = {};
   }

   public CharacterModel getModel()
   {
      return model;
   }

   [mutating]
   public void build()
   {
      model.partCount = Part::Count;

      model.ellipsoid(Part::Body, float3(0.0, 0.0, 0.0), Radii::Body, float3(0.0, 0.0, 0.0),
                      bodyColor, gOutlineThickness);
      model.ellipsoid(Part::EarL, float3(-0.35, -0.1, -0.12), Radii::Ear, float3(0.0, 0.0, 0.0),
                      bodyColor, gOutlineThickness);
      model.ellipsoid(Part::EarR, float3(0.35, -0.1, -0.12), Radii::Ear, float3(0.0, 0.0, 0.2),
                      bodyColor, gOutlineThickness);
      model.ellipsoid(Part::ArmL, float3(-0.35, 0.05, 0.05), Radii::Arm, float3(0.0, 0.0, -0.5),
                      bodyColor, gOutlineThickness);
      model.ellipsoid(Part::ArmR, float3(0.35, 0.05, 0.05), Radii::Arm, float3(0.0, 0.0, 0.5),
                      bodyColor, gOutlineThickness);
      model.ellipsoid(Part::FootL, float3(-0.15, 0.3, 0.08), Radii::Foot, float3(0.0, 0.0, -0.1),
                      bodyColor, gOutlineThickness);
      model.ellipsoid(Part::FootR, float3(0.15, 0.3, 0.08), Radii::Foot, float3(0.0, 0.0, 0.1),
                      bodyColor, gOutlineThickness);
      model.ellipsoid(Part::Trunk, float3(0.0, 0.05, 0.4), Radii::Trunk, float3(0.0, 0.0, 0.0),
                      bodyColor, gOutlineThickness);
      model.setPivot(Part::Trunk, float3(0.0, Radii::Trunk.y, 0.0));

      model.ellipsoid(Part::EyeL, float3(0.0, 0.0, 0.0), Radii::Eye, float3(0.0, 0.0, 0.0),
                      eyeColor, gNoOutline);
      model.placeOnSurface(Part::EyeL, float3(0.0, 0.0, 0.0), Radii::Body, radians(-14.0),
                           radians(20.0));
      model.setFlags(Part::EyeL, PartFlag::FacesViewer);

      model.ellipsoid(Part::EyeR, float3(0.0, 0.0, 0.0), Radii::Eye, float3(0.0, 0.0, 0.0),
                      eyeColor, gNoOutline);
      model.placeOnSurface(Part::EyeR, float3(0.0, 0.0, 0.0), Radii::Body, radians(14.0),
                           radians(20.0));
      model.setFlags(Part::EyeR, PartFlag::FacesViewer);
   }

   public Pose animate(int clip, float time)
   {
      Pose p = identityPose();
      switch (clip)
      {
      case Clip::Walk:
         walk(p, time);
         break;
      case Clip::Jump:
         jump(p, time);
         break;
      case Clip::Strike:
         strike(p, time);
         break;
      default:
         idle(p, time);
         break;
      }
      return p;
   }

   void idle(inout Pose pose, float time)
   {
      float flap = sin(time * 6.0) * 0.1;
      float sway = sin(time * 5.0) * 0.4;
      pose.rotation[Part::EarL].z = -flap;
      pose.rotation[Part::EarR].z = flap;
      pose.rotation[Part::ArmL].z = sway;
      pose.rotation[Part::ArmR].z = -sway;
      pose.rotation[Part::Trunk].z = sin(time * 3.0) * 0.2;
   }

   void walk(inout Pose pose, float time)
   {
      float s = sin(time * 8.0);
      pose.root.y = -abs(s) * 0.03; // bob (-y is up)
      pose.rotation[Part::ArmL].x = s * 0.6;
      pose.rotation[Part::ArmR].x = -s * 0.6;
      pose.offset[Part::FootL].z = s * 0.08;
      pose.offset[Part::FootR].z = -s * 0.08;
   }

   void jump(inout Pose pose, float time)
   {
      float u = saturate(time / 0.8);  // normalized progress
      float arc = 4.0 * u * (1.0 - u); // 0 -> 1 -> 0
      pose.root.y = -arc * 0.4;
      pose.rotation[Part::ArmL].z = -arc * 1.2;
      pose.rotation[Part::ArmR].z = arc * 1.2;

      float squash = 1.0 - 0.15 * (1.0 - smoothstep(0.0, 0.15, min(u, 1.0 - u)));
      float wide = 2.0 - squash;
      pose.scale[Part::Body] = float3(wide, squash, wide);
   }

   void strike(inout Pose pose, float time)
   {
      float u = saturate(time / 0.3);
      float swing = sin(u * Pi);
      pose.rotation[Part::ArmR].z = -swing * 1.8;
      pose.offset[Part::ArmR].z = swing * 0.15;
   }
}
