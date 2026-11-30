#!/bin/bash
cd /workspace/mc
CP=$(cat classpath.txt)
exec java -Xmx3G -Xms1G \
  -Djava.library.path=/workspace/mc/natives/linux/x64 \
  -Dorg.lwjgl.librarypath=/workspace/mc/natives/linux/x64 \
  -Dorg.lwjgl.system.SharedLibraryExtractPath=/workspace/mc/natives/extract \
  -Dio.netty.native.workdir=/workspace/mc/natives/extract \
  -Djna.tmpdir=/workspace/mc/natives/extract \
  -Dminecraft.launcher.brand=minescout-test \
  -Dminecraft.launcher.version=1.0 \
  -DFabricMcEmu="net.minecraft.client.main.Main" \
  -cp "$CP" \
  net.fabricmc.loader.impl.launch.knot.KnotClient \
  --username TestPlayer --version 26.3 --gameDir /workspace/mc \
  --assetsDir /workspace/mc/assets --assetIndex 34 \
  --uuid 00000000000000000000000000000001 --accessToken 0 \
  --userType legacy --versionType release
