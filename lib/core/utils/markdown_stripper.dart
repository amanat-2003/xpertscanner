class MarkdownStripper {
  /// Strips markdown characters from text to make it suitable for TTS.
  static String stripMarkdown(String markdown) {
    String text = markdown;
    
    // Remove headers (# Header)
    text = text.replaceAll(RegExp(r'#+\s*'), '');
    
    // Remove bold and italic (**bold**, *italic*, __bold__, _italic_)
    text = text.replaceAll(RegExp(r'\*\*|__|[\*_]'), '');
    
    // Remove links [text](url) -> text
    text = text.replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^\)]+\)'), (match) {
      return match.group(1) ?? '';
    });
    
    // Remove inline code block (`code`)
    text = text.replaceAll(RegExp(r'`'), '');
    
    // Remove blockquotes (> text)
    text = text.replaceAll(RegExp(r'>\s*'), '');
    
    // Remove extra newlines or spaces created by stripping
    text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    
    return text.trim();
  }

  /// Chunks plain text into sentences for better pause/resume support in TTS.
  static List<String> chunkIntoSentences(String text) {
    if (text.trim().isEmpty) return [];

    // Split by common sentence terminators (. ! ?) followed by space or newline
    // Also include newline itself as a breaker if it separates paragraphs.
    final RegExp sentenceBreak = RegExp(r'(?<=[.!?])\s+|(?=\n)');
    
    List<String> rawChunks = text.split(sentenceBreak);
    
    List<String> validChunks = [];
    for (String chunk in rawChunks) {
      String cleanChunk = chunk.trim();
      if (cleanChunk.isNotEmpty) {
        validChunks.add(cleanChunk);
      }
    }
    
    return validChunks;
  }
}
