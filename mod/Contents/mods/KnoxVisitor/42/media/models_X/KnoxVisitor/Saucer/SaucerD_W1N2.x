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

Material SaucerD_W1N2_Material {
 1.000000;1.000000;1.000000;1.000000;;
 9.999999;
 0.000000;0.000000;0.000000;;
 0.000000;0.000000;0.000000;;

 TextureFilename {
  "SaucerD_W1N2.png";
 }
}

Frame SaucerD_W1N2 {
 

 FrameTransformMatrix {
  1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000;;
 }

 Mesh SaucerD_W1N2 {
  14;
  -0.500000;0.054328;-0.165918;,
  -0.458264;0.056651;-0.153291;,
  -0.500000;0.051285;-0.130807;,
  -0.500000;0.059305;-0.078900;,
  -0.500000;0.042650;-0.165918;,
  -0.458264;0.036651;-0.153291;,
  -0.458264;0.056651;-0.153291;,
  -0.500000;0.054328;-0.165918;,
  -0.458264;0.056651;-0.153291;,
  -0.500000;0.048737;-0.078900;,
  -0.500000;0.059305;-0.078900;,
  -0.500000;0.034328;-0.165918;,
  -0.458264;0.036651;-0.153291;,
  -0.500000;0.039305;-0.078900;;
  8;
  3;0,2,1;,
  3;2,3,1;,
  3;4,6,5;,
  3;4,7,6;,
  3;8,10,9;,
  3;11,4,5;,
  3;8,13,12;,
  3;8,9,13;;

  MeshNormals {
   14;
   -0.105457;0.993887;0.032683;,
   -0.135034;0.990739;-0.014216;,
   -0.119235;0.992852;-0.005343;,
   -0.180744;0.981609;-0.061444;,
   0.233472;0.000000;-0.972364;,
   0.289580;0.000000;-0.957154;,
   0.289581;0.000000;-0.957153;,
   0.233473;0.000000;-0.972363;,
   0.872122;0.000000;0.489289;,
   0.868238;0.000000;0.496148;,
   0.868382;0.000000;0.495895;,
   0.230443;0.000000;-0.973086;,
   0.872122;0.000000;0.489289;,
   0.868238;0.000000;0.496148;;
   8;
   3;0,2,1;,
   3;2,3,1;,
   3;4,6,5;,
   3;4,7,6;,
   3;8,10,9;,
   3;11,4,5;,
   3;8,13,12;,
   3;8,9,13;;
  }

  MeshMaterialList {
   1;
   8;
   0,
   0,
   0,
   0,
   0,
   0,
   0,
   0;
   { SaucerD_W1N2_Material }
  }

  MeshTextureCoords c1 {
   14;
   0.234375;0.357691;,
   0.393095;0.343643;,
   0.259751;0.232251;,
   0.300167;0.046875;,
   0.535424;0.049499;,
   0.500000;0.181563;,
   0.585120;0.187835;,
   0.585120;0.053147;,
   0.065691;0.414363;,
   0.079515;0.049595;,
   0.046875;0.052635;,
   0.500000;0.046875;,
   0.127483;0.408635;,
   0.108667;0.046875;;
  }
 }
}
