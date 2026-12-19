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

Material TruckV1B_W1S1_Material {
 1.000000;1.000000;1.000000;1.000000;;
 9.999999;
 0.000000;0.000000;0.000000;;
 0.000000;0.000000;0.000000;;

 TextureFilename {
  "TruckV1B_W1S1.png";
 }
}

Frame TruckV1B_W1S1 {
 

 FrameTransformMatrix {
  1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000;;
 }

 Mesh TruckV1B_W1S1 {
  11;
  -0.493805;1.847860;-0.500000;,
  -0.500000;1.851897;-0.496384;,
  -0.500000;1.888302;-0.500000;,
  -0.500000;1.754213;-0.492083;,
  -0.489783;1.752777;-0.500000;,
  -0.500000;1.736087;-0.500000;,
  -0.479010;1.751262;-0.500000;,
  -0.500000;1.754212;-0.486681;,
  -0.489783;1.752777;-0.500000;,
  -0.500000;1.754213;-0.492083;,
  -0.500000;1.755959;-0.500000;;
  5;
  3;0,2,1;,
  3;3,5,4;,
  3;6,1,7;,
  3;6,0,1;,
  3;8,10,9;;

  MeshNormals {
   11;
   0.572840;0.080609;0.815694;,
   0.570814;0.080908;0.817084;,
   0.570337;0.080978;0.817410;,
   0.503519;-0.332684;0.797365;,
   0.506862;-0.333209;0.795024;,
   0.499018;-0.350394;0.792594;,
   0.579595;0.079605;0.811007;,
   0.572989;0.080587;0.815591;,
   0.278417;0.937072;0.210667;,
   0.277550;0.937179;0.211332;,
   0.277801;0.937148;0.211139;;
   5;
   3;0,2,1;,
   3;3,5,4;,
   3;6,1,7;,
   3;6,0,1;,
   3;8,10,9;;
  }

  MeshMaterialList {
   1;
   5;
   0,
   0,
   0,
   0,
   0;
   { TruckV1B_W1S1_Material }
  }

  MeshTextureCoords c1 {
   11;
   0.090843;0.123579;,
   0.106203;0.118107;,
   0.109243;0.046875;,
   0.203765;0.046875;,
   0.203125;0.073499;,
   0.241589;0.061979;,
   0.046875;0.306811;,
   0.097979;0.309307;,
   0.343750;0.046875;,
   0.363686;0.062299;,
   0.364454;0.046939;;
  }
 }
}
