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

Material SaucerD_W1S0_Material {
 1.000000;1.000000;1.000000;1.000000;;
 9.999999;
 0.000000;0.000000;0.000000;;
 0.000000;0.000000;0.000000;;

 TextureFilename {
  "SaucerD_W1S0.png";
 }
}

Frame SaucerD_W1S0 {
 

 FrameTransformMatrix {
  1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000;;
 }

 Mesh SaucerD_W1S0 {
  18;
  -0.500000;0.078700;0.234048;,
  -0.450388;0.060000;0.209138;,
  -0.500000;0.097776;0.258153;,
  -0.500000;0.058900;0.234048;,
  -0.450388;0.060000;0.209138;,
  -0.500000;0.078700;0.234048;,
  -0.500000;0.045471;0.258153;,
  -0.450388;0.060000;0.209138;,
  -0.500000;0.058900;0.234048;,
  -0.500000;0.057861;0.305032;,
  -0.450388;0.060000;0.209138;,
  -0.500000;0.045471;0.258153;,
  -0.500000;0.096369;0.305032;,
  -0.450388;0.060000;0.209138;,
  -0.500000;0.057861;0.305032;,
  -0.500000;0.097776;0.258153;,
  -0.450388;0.060000;0.209138;,
  -0.500000;0.096369;0.305032;;
  6;
  3;0,2,1;,
  3;3,5,4;,
  3;6,8,7;,
  3;9,11,10;,
  3;12,14,13;,
  3;15,17,16;;

  MeshNormals {
   18;
   -0.016026;0.784046;-0.620496;,
   -0.016026;0.784046;-0.620496;,
   -0.016026;0.784046;-0.620496;,
   -0.448712;0.000000;-0.893676;,
   -0.448712;0.000000;-0.893676;,
   -0.448712;0.000000;-0.893676;,
   -0.219514;-0.852264;-0.474826;,
   -0.219514;-0.852264;-0.474826;,
   -0.219514;-0.852264;-0.474826;,
   0.472129;-0.852266;0.225249;,
   0.472129;-0.852266;0.225249;,
   0.472129;-0.852266;0.225249;,
   0.888173;0.000000;0.459509;,
   0.888173;0.000000;0.459509;,
   0.888173;0.000000;0.459509;,
   0.620256;0.784046;0.023541;,
   0.620256;0.784046;0.023541;,
   0.620256;0.784046;0.023541;;
   6;
   3;0,2,1;,
   3;3,5,4;,
   3;6,8,7;,
   3;9,11,10;,
   3;12,14,13;,
   3;15,17,16;;
  }

  MeshMaterialList {
   1;
   6;
   0,
   0,
   0,
   0,
   0,
   0;
   { SaucerD_W1S0_Material }
  }

  MeshTextureCoords c1 {
   18;
   0.046875;0.250555;,
   0.113403;0.466107;,
   0.121979;0.183419;,
   0.758549;0.251323;,
   0.832117;0.046875;,
   0.703125;0.227995;,
   0.832117;0.322715;,
   0.832117;0.046875;,
   0.758549;0.251323;,
   0.460975;0.046875;,
   0.607919;0.446747;,
   0.607919;0.167611;,
   0.359375;0.090651;,
   0.607919;0.446747;,
   0.460975;0.046875;,
   0.121979;0.183419;,
   0.113403;0.466107;,
   0.259867;0.046875;;
  }
 }
}
