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

Material SaucerD_W1S1_Material {
 1.000000;1.000000;1.000000;1.000000;;
 9.999999;
 0.000000;0.000000;0.000000;;
 0.000000;0.000000;0.000000;;

 TextureFilename {
  "SaucerD_W1S1.png";
 }
}

Frame SaucerD_W1S1 {
 

 FrameTransformMatrix {
  1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000;;
 }

 Mesh SaucerD_W1S1 {
  18;
  -0.500000;0.052047;-0.360637;,
  -0.483909;0.053940;-0.361778;,
  -0.420267;0.082235;-0.251279;,
  -0.500000;0.065633;-0.285542;,
  -0.500000;0.075009;-0.233255;,
  -0.500000;0.057026;-0.391852;,
  -0.483909;0.053940;-0.361778;,
  -0.420267;0.062235;-0.251279;,
  -0.420267;0.082235;-0.251279;,
  -0.420267;0.062235;-0.251279;,
  -0.500000;0.063920;-0.233255;,
  -0.500000;0.075009;-0.233255;,
  -0.420267;0.082235;-0.251279;,
  -0.500000;0.048111;-0.391852;,
  -0.500000;0.057026;-0.391852;,
  -0.483909;0.033940;-0.361778;,
  -0.500000;0.055009;-0.233255;,
  -0.500000;0.037026;-0.391852;;
  12;
  3;0,2,1;,
  3;0,3,2;,
  3;3,4,2;,
  3;5,0,1;,
  3;6,8,7;,
  3;9,11,10;,
  3;9,12,11;,
  3;13,14,6;,
  3;6,7,15;,
  3;9,10,16;,
  3;17,6,15;,
  3;17,13,6;;

  MeshNormals {
   18;
   -0.117339;0.991741;-0.051772;,
   -0.120567;0.991129;-0.055918;,
   -0.127697;0.976107;-0.175810;,
   -0.113974;0.986245;-0.119711;,
   -0.130642;0.975969;-0.174408;,
   -0.120263;0.992324;0.028816;,
   0.873961;0.000000;-0.485997;,
   0.866550;0.000000;-0.499091;,
   0.866550;0.000000;-0.499091;,
   0.220498;0.000000;0.975388;,
   0.180357;0.000000;0.983601;,
   0.180357;0.000000;0.983601;,
   0.220498;0.000000;0.975388;,
   0.854306;0.000000;-0.519771;,
   0.852926;0.000000;-0.522032;,
   0.874586;0.000000;-0.484871;,
   0.173962;0.000000;0.984752;,
   0.854677;0.000000;-0.519161;;
   12;
   3;0,2,1;,
   3;0,3,2;,
   3;3,4,2;,
   3;5,0,1;,
   3;6,8,7;,
   3;9,11,10;,
   3;9,12,11;,
   3;13,14,6;,
   3;6,7,15;,
   3;9,10,16;,
   3;17,6,15;,
   3;17,13,6;;
  }

  MeshMaterialList {
   1;
   12;
   0,
   0,
   0,
   0,
   0,
   0,
   0,
   0,
   0,
   0,
   0,
   0;
   { SaucerD_W1S1_Material }
  }

  MeshTextureCoords c1 {
   18;
   0.369484;0.216340;,
   0.388276;0.263916;,
   0.792164;0.299094;,
   0.584698;0.116454;,
   0.734513;0.046875;,
   0.281250;0.259627;,
   0.109701;0.157388;,
   0.110172;0.559560;,
   0.172998;0.563573;,
   0.118226;0.904166;,
   0.083381;0.675639;,
   0.046875;0.680289;,
   0.052410;0.912580;,
   0.098215;0.049117;,
   0.126224;0.050888;,
   0.046875;0.153375;,
   0.112690;0.671875;,
   0.063398;0.046875;;
  }
 }
}
