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

Material SaucerA_W3S0_Material {
 1.000000;1.000000;1.000000;1.000000;;
 9.999999;
 0.000000;0.000000;0.000000;;
 0.000000;0.000000;0.000000;;

 TextureFilename {
  "SaucerA_W3S0.png";
 }
}

Frame SaucerA_W3S0 {
 

 FrameTransformMatrix {
  1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000;;
 }

 Mesh SaucerA_W3S0 {
  7;
  -0.500000;0.144755;0.479925;,
  -0.469618;0.000000;0.475063;,
  -0.465627;0.000000;0.500000;,
  -0.500000;0.159680;0.500000;,
  -0.500000;0.000000;0.479924;,
  -0.469618;0.000000;0.475063;,
  -0.500000;0.144755;0.479925;;
  3;
  3;0,2,1;,
  3;0,3,2;,
  3;4,6,5;;

  MeshNormals {
   7;
   0.965858;0.207912;-0.154565;,
   0.965858;0.207912;-0.154565;,
   0.965858;0.207912;-0.154565;,
   0.965859;0.207911;-0.154564;,
   -0.158014;0.000000;-0.987437;,
   -0.158014;0.000000;-0.987437;,
   -0.158014;0.000000;-0.987437;;
   3;
   3;0,2,1;,
   3;0,3,2;,
   3;4,6,5;;
  }

  MeshMaterialList {
   1;
   3;
   0,
   0,
   0;
   { SaucerA_W3S0_Material }
  }

  MeshTextureCoords c1 {
   7;
   0.135131;0.649019;,
   0.135131;0.092571;,
   0.046875;0.046875;,
   0.065851;0.670523;,
   0.336231;0.056987;,
   0.234375;0.046875;,
   0.234375;0.621691;;
  }
 }
}
