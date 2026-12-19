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

Material SaucerD_E1S1_Material {
 1.000000;1.000000;1.000000;1.000000;;
 9.999999;
 0.000000;0.000000;0.000000;;
 0.000000;0.000000;0.000000;;

 TextureFilename {
  "SaucerD_E1S1.png";
 }
}

Frame SaucerD_E1S1 {
 

 FrameTransformMatrix {
  1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000;;
 }

 Mesh SaucerD_E1S1 {
  9;
  0.500000;0.008740;-0.127830;,
  0.494141;0.004938;-0.141511;,
  0.500000;0.007031;-0.121175;,
  0.500000;0.000365;-0.141305;,
  0.494141;0.004938;-0.141511;,
  0.500000;0.004052;-0.165388;,
  0.500000;0.012417;-0.142146;,
  0.500000;0.007031;-0.121175;,
  0.500000;0.004052;-0.165388;;
  5;
  3;0,2,1;,
  3;3,5,4;,
  3;6,0,1;,
  3;7,3,4;,
  3;8,6,1;;

  MeshNormals {
   9;
   0.784593;-0.619997;0.004290;,
   0.788044;-0.614998;0.027645;,
   0.783226;-0.621723;-0.004193;,
   0.615093;0.784695;-0.076909;,
   0.615323;0.785446;-0.066726;,
   0.615625;0.787337;-0.033281;,
   0.788044;-0.614998;0.027644;,
   0.609540;0.786538;-0.099090;,
   0.788249;-0.612322;0.061036;;
   5;
   3;0,2,1;,
   3;3,5,4;,
   3;6,0,1;,
   3;7,3,4;,
   3;8,6,1;;
  }

  MeshMaterialList {
   1;
   5;
   0,
   0,
   0,
   0,
   0;
   { SaucerD_E1S1_Material }
  }

  MeshTextureCoords c1 {
   9;
   0.314284;0.050459;,
   0.278188;0.091355;,
   0.337132;0.046875;,
   0.070459;0.131547;,
   0.046875;0.126587;,
   0.047195;0.233051;,
   0.265100;0.058203;,
   0.092571;0.046875;,
   0.187500;0.110203;;
  }
 }
}
