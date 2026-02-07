// Conditional Export to handle Platform differences for IMAP (Sockets)
export 'imap/generic_imap_service_native.dart' 
  if (dart.library.html) 'imap/generic_imap_service_web.dart';
