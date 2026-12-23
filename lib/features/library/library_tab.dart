/// The tabs of the library, by the names used in `/library?tab=…`.
enum LibraryTab {
  likes('Likes'),
  playlists('Playlists'),
  albums('Albums'),
  following('Following'),
  history('History');

  const LibraryTab(this.label);
  final String label;

  /// Unknown names land on the likes. Stations used to be a tab; saved links
  /// to it open the playlists.
  static LibraryTab of(String? name) =>
      name == 'stations' ? playlists : values.asNameMap()[name] ?? likes;
}
