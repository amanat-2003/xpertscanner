/// Two save modes for the PDF generator. Compressed re-encodes via
/// flutter_image_compress; original passes raw bytes to pw.MemoryImage.
enum PdfQuality { original, compressed }
