/// Configurație centralizată pentru tile server
/// Schimbă aici pentru a folosi tile server local sau extern
class TileServerConfig {
  // URL-ul tile server-ului local (Docker)
  // Pentru development pe PC: http://192.168.1.7:8080
  // Pentru emulator Android: http://10.0.2.2:8080
  static const String _localTileServerUrl = 'http://192.168.1.7:8080';
  
  // Fallback extern (când tile server-ul local nu e disponibil)
  static const String _fallbackTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  
  // Setare: folosește tile server local sau extern
  static const bool useLocalTileServer = true;
  
  /// URL pentru raster tiles (PNG)
  /// TileServer-GL servește raster tiles la: /styles/{style}/{z}/{x}/{y}.png
  static String get rasterTileUrl {
    if (useLocalTileServer) {
      return '$_localTileServerUrl/styles/basic/{z}/{x}/{y}.png';
    }
    return _fallbackTileUrl;
  }
  
  /// URL pentru raster tiles cu subdomain (pentru load balancing/caching)
  /// Nu e necesar pentru server local, dar păstrăm pentru compatibilitate
  static String get rasterTileUrlTemplate {
    if (useLocalTileServer) {
      return '$_localTileServerUrl/styles/basic/{z}/{x}/{y}.png';
    }
    return 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png';
  }
  
  /// Subdomains pentru tile URL (doar pentru extern)
  static List<String> get subdomains {
    if (useLocalTileServer) {
      return []; // Nu avem nevoie de subdomains pentru server local
    }
    return ['a', 'b', 'c'];
  }
  
  /// URL pentru descărcare offline tiles
  static String getTileDownloadUrl(int z, int x, int y) {
    if (useLocalTileServer) {
      return '$_localTileServerUrl/styles/basic/$z/$x/$y.png';
    }
    return 'https://tile.openstreetmap.org/$z/$x/$y.png';
  }
  
  /// Attribution text
  static const String attribution = '© OpenStreetMap contributors';
  
  /// Base URL pentru tile server (util pentru health checks)
  static String get baseUrl => _localTileServerUrl;
}
