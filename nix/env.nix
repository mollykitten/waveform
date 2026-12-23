{
  pkgs,
  toolchain,
  ...
}: [
  {
    name = "CC";
    value = "clang";
  }
  {
    name = "CXX";
    value = "clang++";
  }
  {
    name = "GIO_EXTRA_MODULES";
    value = "${pkgs.glib-networking}/lib/gio/modules";
  }
  # without the schemas GTK reports dpi -1 and WebKit lays pages out at a negative scale
  {
    name = "XDG_DATA_DIRS";
    prefix = "${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}";
  }
  {
    name = "LD_LIBRARY_PATH";
    value = pkgs.lib.makeLibraryPath toolchain.pluginLibraries;
  }
]
