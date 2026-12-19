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

Material SaucerA_W3S1_Material {
 1.000000;1.000000;1.000000;1.000000;;
 9.999999;
 0.000000;0.000000;0.000000;;
 0.000000;0.000000;0.000000;;

 TextureFilename {
  "SaucerA_W3S1.png";
 }
}

Frame SaucerA_W3S1 {
 

 FrameTransformMatrix {
  1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000;;
 }

 Mesh SaucerA_W3S1 {
  8;
  -0.462665;0.000000;-0.481490;,
  -0.500000;0.160239;-0.499248;,
  -0.500000;0.159680;-0.500000;,
  -0.465627;0.000000;-0.500000;,
  -0.500000;0.177883;-0.475515;,
  -0.462665;0.000000;-0.481490;,
  -0.500000;0.000000;-0.475515;,
  -0.500000;0.177883;-0.475515;;
  4;
  3;0,2,1;,
  3;0,3,2;,
  3;4,6,5;,
  3;0,1,7;;

  MeshNormals {
   8;
   0.965858;0.207912;-0.154565;,
   0.965859;0.207911;-0.154564;,
   0.965859;0.207911;-0.154564;,
   0.965858;0.207912;-0.154565;,
   0.158010;-0.000001;0.987437;,
   0.158014;-0.000001;0.987437;,
   0.158014;-0.000001;0.987437;,
   0.965859;0.207911;-0.154564;;
   4;
   3;0,2,1;,
   3;0,3,2;,
   3;4,6,5;,
   3;0,1,7;;
  }

  MeshMaterialList {
   1;
   4;
   0,
   0,
   0,
   0;
   { SaucerA_W3S1_Material }
  }

  MeshTextureCoords c1 {
   8;
   0.046875;0.046875;,
   0.128795;0.705243;,
   0.131387;0.704443;,
   0.112411;0.080795;,
   0.366535;0.715771;,
   0.366535;0.046875;,
   0.234375;0.066075;,
   0.046875;0.730683;;
  }
 }
}
