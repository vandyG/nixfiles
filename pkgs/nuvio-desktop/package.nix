{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  copyDesktopItems,
  makeDesktopItem,
  alsa-lib,
  fontconfig,
  freetype,
  libGL,
  libglvnd,
  libx11,
  libxext,
  libxi,
  libxrender,
  libxtst,
  libxcomposite,
  libxxf86vm,
  zlib,
  mpv-unwrapped,
  webkitgtk_4_1,
  glib,
  glib-networking,
  gtk3,
  cairo,
  gst_all_1,
  xdg-utils,
}:

let
  # Libraries the JVM/JNA dlopen()s at runtime (not visible to autoPatchelf),
  # incl. deps of libplayer_bridge.so, which is extracted from a jar into
  # ~/.cache/nuvio at startup.
  runtimeLibs = [
    stdenv.cc.cc.lib
    cairo
    alsa-lib
    fontconfig
    freetype
    libGL
    libglvnd
    zlib
    mpv-unwrapped
    webkitgtk_4_1
    gtk3
    glib
    libx11
    libxext
    libxi
    libxrender
    libxtst
    libxcomposite
    libxxf86vm
  ];
  gstPlugins = with gst_all_1; [
    gstreamer
    gst-plugins-base
    gst-plugins-good
    gst-libav
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "nuvio-desktop";
  version = "0.1.41-alpha";

  src = fetchurl {
    url = "https://github.com/NuvioMedia/NuvioDesktop/releases/download/${finalAttrs.version}/Nuvio-Linux-x86_64-${finalAttrs.version}.deb";
    hash = "sha256-4EMikjwjOSW0ALxyu1+xJZ8zSQpa/meVsJgQuWO7sF4=";
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    makeWrapper
    copyDesktopItems
  ];

  buildInputs = runtimeLibs ++ [ stdenv.cc.cc.lib ];

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x $src .
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/opt $out/bin
    cp -r opt/nuvio $out/opt/nuvio

    install -Dm644 opt/nuvio/lib/Nuvio.png $out/share/icons/hicolor/512x512/apps/nuvio.png

    makeWrapper $out/opt/nuvio/bin/Nuvio $out/bin/nuvio \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs} \
      --prefix GIO_EXTRA_MODULES : ${glib-networking}/lib/gio/modules \
      --prefix GST_PLUGIN_SYSTEM_PATH_1_0 : ${lib.makeSearchPathOutput "lib" "lib/gstreamer-1.0" gstPlugins} \
      --prefix PATH : ${lib.makeBinPath [ xdg-utils ]}

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "nuvio";
      desktopName = "Nuvio";
      exec = "nuvio %U";
      icon = "nuvio";
      categories = [
        "AudioVideo"
        "Video"
      ];
    })
  ];

  meta = {
    description = "Nuvio media app (desktop, alpha)";
    homepage = "https://github.com/NuvioMedia/NuvioDesktop";
    license = lib.licenses.gpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode lib.sourceTypes.binaryBytecode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "nuvio";
  };
})
