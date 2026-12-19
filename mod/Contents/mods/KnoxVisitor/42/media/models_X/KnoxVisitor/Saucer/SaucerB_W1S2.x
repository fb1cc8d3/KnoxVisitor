xof 0303txt 0032
template ColorRGBA {
 <35ff44e0-6c7c-11cf-8f52-0040333594a3>
 FLOAT red;
 FLOAT green;
 FLOAT blue;
 FLOAT alpha;
}

template ColorRGB {
 <d3e16e81-7835-11cf-8f52-0040333594a3>
 FLOAT red;
 FLOAT green;
 FLOAT blue;
}

template Material {
 <3d82ab4d-62da-11cf-ab39-0020af71e433>
 ColorRGBA faceColor;
 FLOAT power;
 ColorRGB specularColor;
 ColorRGB emissiveColor;
 [...]
}

template TextureFilename {
 <a42790e1-7810-11cf-8f52-0040333594a3>
 STRING filename;
}

template Frame {
 <3d82ab46-62da-11cf-ab39-0020af71e433>
 [...]
}

template Matrix4x4 {
 <f6f23f45-7686-11cf-8f52-0040333594a3>
 array FLOAT matrix[16];
}

template FrameTransformMatrix {
 <f6f23f41-7686-11cf-8f52-0040333594a3>
 Matrix4x4 frameMatrix;
}

template Vector {
 <3d82ab5e-62da-11cf-ab39-0020af71e433>
 FLOAT x;
 FLOAT y;
 FLOAT z;
}

template MeshFace {
 <3d82ab5f-62da-11cf-ab39-0020af71e433>
 DWORD nFaceVertexIndices;
 array DWORD faceVertexIndices[nFaceVertexIndices];
}

template Mesh {
 <3d82ab44-62da-11cf-ab39-0020af71e433>
 DWORD nVertices;
 array Vector vertices[nVertices];
 DWORD nFaces;
 array MeshFace faces[nFaces];
 [...]
}

template MeshNormals {
 <f6f23f43-7686-11cf-8f52-0040333594a3>
 DWORD nNormals;
 array Vector normals[nNormals];
 DWORD nFaceNormals;
 array MeshFace faceNormals[nFaceNormals];
}

template MeshMaterialList {
 <f6f23f42-7686-11cf-8f52-0040333594a3>
 DWORD nMaterials;
 DWORD nFaceIndexes;
 array DWORD faceIndexes[nFaceIndexes];
 [Material <3d82ab4d-62da-11cf-ab39-0020af71e433>]
}

template Coords2d {
 <f6f23f44-7686-11cf-8f52-0040333594a3>
 FLOAT u;
 FLOAT v;
}

template MeshTextureCoords {
 <f6f23f40-7686-11cf-8f52-0040333594a3>
 DWORD nTextureCoords;
 array Coords2d textureCoords[nTextureCoords];
}

Material SaucerB_W1S2_Material {
 1.000000;1.000000;1.000000;1.000000;;
 9.999999;
 0.000000;0.000000;0.000000;;
 0.000000;0.000000;0.000000;;

 TextureFilename {
  "SaucerB_W1S2.png";
 }
}

Frame SaucerB_W1S2 {
 

 FrameTransformMatrix {
  1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000;;
 }

 Mesh SaucerB_W1S2 {
  13;
  0.500000;0.642938;-0.438505;,
  0.495845;0.646397;-0.434424;,
  0.500000;0.644578;-0.438823;,
  0.492397;0.617923;-0.424951;,
  0.472669;0.617433;-0.500000;,
  0.473284;0.620388;-0.500000;,
  0.495845;0.646397;-0.434424;,
  0.468518;0.597489;-0.500000;,
  0.467638;0.589381;-0.496913;,
  0.466581;0.588792;-0.500000;,
  0.466440;0.588158;-0.500000;,
  0.500000;0.614594;-0.433000;,
  0.492397;0.617923;-0.424951;;
  9;
  3;0,2,1;,
  3;3,5,4;,
  3;3,6,5;,
  3;7,9,8;,
  3;8,9,10;,
  3;11,1,12;,
  3;11,0,1;,
  3;3,7,8;,
  3;3,4,7;;

  MeshNormals {
   13;
   0.746780;0.126782;0.652875;,
   0.746754;0.126797;0.652902;,
   0.746781;0.126781;0.652874;,
   -0.948436;0.197363;0.248027;,
   -0.943438;0.202383;0.262614;,
   -0.943505;0.202318;0.262424;,
   -0.948436;0.197361;0.248028;,
   -0.942680;0.203119;0.264758;,
   -0.942583;0.203213;0.265033;,
   -0.942471;0.203320;0.265348;,
   -0.942464;0.203328;0.265368;,
   0.746799;0.126771;0.652855;,
   0.746754;0.126798;0.652902;;
   9;
   3;0,2,1;,
   3;3,5,4;,
   3;3,6,5;,
   3;7,9,8;,
   3;8,9,10;,
   3;11,1,12;,
   3;11,0,1;,
   3;3,7,8;,
   3;3,4,7;;
  }

  MeshMaterialList {
   1;
   9;
   0,
   0,
   0,
   0,
   0,
   0,
   0,
   0,
   0;
   { SaucerB_W1S2_Material }
  }

  MeshTextureCoords c1 {
   13;
   0.206613;0.062331;,
   0.203125;0.050299;,
   0.203317;0.061979;,
   0.104827;0.209755;,
   0.052155;0.070267;,
   0.046875;0.072635;,
   0.047163;0.214875;,
   0.087803;0.054395;,
   0.104507;0.053659;,
   0.103387;0.047387;,
   0.104539;0.046875;,
   0.263573;0.068251;,
   0.263253;0.046875;;
  }
 }
}
