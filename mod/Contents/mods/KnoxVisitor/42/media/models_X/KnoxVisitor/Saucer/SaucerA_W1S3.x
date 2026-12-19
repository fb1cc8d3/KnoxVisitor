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

Material SaucerA_W1S3_Material {
 1.000000;1.000000;1.000000;1.000000;;
 9.999999;
 0.000000;0.000000;0.000000;;
 0.000000;0.000000;0.000000;;

 TextureFilename {
  "SaucerA_W1S3.png";
 }
}

Frame SaucerA_W1S3 {
 

 FrameTransformMatrix {
  1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000;;
 }

 Mesh SaucerA_W1S3 {
  6;
  -0.489156;0.752000;-0.499610;,
  -0.500000;0.754462;-0.495323;,
  -0.500000;0.756703;-0.495646;,
  -0.488592;0.751863;-0.500000;,
  -0.488904;0.753960;-0.500000;,
  -0.500000;0.786934;-0.500000;;
  4;
  3;0,2,1;,
  3;3,4,0;,
  3;4,2,0;,
  3;4,5,2;;

  MeshNormals {
   6;
   0.488580;0.109533;0.865617;,
   0.486202;0.110090;0.866884;,
   0.485932;0.110153;0.867027;,
   0.488774;0.109491;0.865512;,
   0.488580;0.109533;0.865617;,
   0.485030;0.110364;0.867505;;
   4;
   3;0,2,1;,
   3;3,4,0;,
   3;4,2,0;,
   3;4,5,2;;
  }

  MeshMaterialList {
   1;
   4;
   0,
   0,
   0,
   0;
   { SaucerA_W1S3_Material }
  }

  MeshTextureCoords c1 {
   6;
   0.048699;0.048507;,
   0.046875;0.073563;,
   0.052251;0.073883;,
   0.048763;0.046875;,
   0.053595;0.048219;,
   0.124859;0.078203;;
  }
 }
}
