// Riconosce il tipo di un file dal contenuto, non dal nome: l'AI risponde
// con un errore 400 se le diciamo che è una foto e invece è un PDF.

String? tipoDaContenuto(List<int> b) {
  if (b.length < 12) return null;
  String testo(int da, int a) => String.fromCharCodes(b.sublist(da, a));

  if (b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) return 'image/jpeg';
  if (b[0] == 0x89 && testo(1, 4) == 'PNG') return 'image/png';
  if (testo(0, 4) == 'RIFF' && testo(8, 12) == 'WEBP') return 'image/webp';
  if (testo(0, 4) == 'GIF8') return 'image/gif';
  if (testo(4, 8) == 'ftyp') {
    const marche = ['heic', 'heix', 'hevc', 'mif1', 'msf1', 'heif'];
    if (marche.contains(testo(8, 12))) return 'image/heic';
  }
  // Alcuni PDF hanno qualche byte prima dell'intestazione.
  if (testo(0, b.length < 1024 ? b.length : 1024).contains('%PDF')) {
    return 'application/pdf';
  }
  return null;
}
