String friendlyError(Object e) {
  final s = e.toString().toLowerCase();

  if (s.contains('socketexception') ||
      s.contains('failed host lookup') ||
      s.contains('clientexception')) {
    return 'Internet nahi chal raha. Net check karke dobara try karo.';
  }
  if (s.contains('timeout')) {
    return 'Jawab aane me der lag gayi. Dobara try karo.';
  }
  if (s.startsWith('429')) {
    return 'Gemini ki limit khatam ho gayi. Thodi der baad try karo.';
  }
  if (s.startsWith('401') || s.startsWith('403') || s.contains('api key')) {
    return 'API key galat hai ya kaam nahi kar rahi.';
  }
  if (s.contains('404')) {
    return 'Ye Gemini model abhi available nahi hai.';
  }
  if (s.contains('429') || s.contains('quota')) {
    return 'Gemini ki limit khatam ho gayi. Thodi der baad try karo.';
  }
  if (s.contains('500') || s.contains('503')) {
    return 'Gemini abhi busy hai. Thodi der baad try karo.';
  }
  return 'Kuch gadbad ho gayi. Dobara try karo.';
}
