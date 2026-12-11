import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:printing/printing.dart';
import 'device_id_service.dart';
import 'file_tipo.dart';
import 'web_search_service.dart';

// ---------------------------------------------------------------------------
// Servizio Google Gemini AI — Singleton
// - Modelli: gemini-2.5-flash (analisi), gemini-2.5-flash-lite (chat veloce)
// - Le richieste passano dal nostro proxy Cloudflare Worker; l'API key
//   Gemini vive SOLO sul server, mai nel binario app.
// ---------------------------------------------------------------------------
class GeminiService {
  static final GeminiService _instance = GeminiService._();
  factory GeminiService() => _instance;
  GeminiService._();

  static const _model = 'gemini-2.5-flash';
  static const _modelFast = 'gemini-2.5-flash-lite';
  static const _baseUrl =
      'https://bonus-italia-ai.alutori.workers.dev/v1beta/models';

  Uri _endpoint(String model) =>
      Uri.parse('$_baseUrl/$model:generateContent');

  Future<Map<String, String>> _headers() async {
    final deviceId = await DeviceIdService.getId();
    return {
      'Content-Type': 'application/json',
      'X-Device-Id': deviceId,
    };
  }

  // ── Verifica connessione API ──
  Future<bool> testConnection() async {
    try {
      final response = await http.post(
        _endpoint(_model),
        headers: await _headers(),
        body: jsonEncode({
          'contents': [
            {'role': 'user', 'parts': [{'text': 'OK'}]}
          ],
          'generationConfig': {'maxOutputTokens': 8},
        }),
      );
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ── Chat testuale ──
  Future<AiResponse> chat({
    required List<Map<String, dynamic>> messages,
    String? systemPrompt,
    bool useGoogleSearch = false,
    int maxTokens = 2048,
    int timeoutSeconds = 30,
  }) async {
    final geminiContents = <Map<String, dynamic>>[];
    for (final msg in messages) {
      final role = msg['role'] as String;
      if (role == 'system') continue;
      final geminiRole = role == 'assistant' ? 'model' : 'user';
      final content = msg['content'];
      String text;
      if (content is String) {
        text = content;
      } else if (content is List) {
        text = content
            .whereType<Map>()
            .where((c) => c['type'] == 'text')
            .map((c) => c['text'] as String)
            .join(' ');
      } else {
        continue;
      }
      geminiContents.add({
        'role': geminiRole,
        'parts': [{'text': text}],
      });
    }

    final body = <String, dynamic>{
      'contents': geminiContents,
      'generationConfig': {'maxOutputTokens': maxTokens},
    };
    if (useGoogleSearch) {
      body['tools'] = [{'google_search': {}}];
    }
    if (systemPrompt != null && systemPrompt.isNotEmpty) {
      body['systemInstruction'] = {
        'parts': [{'text': systemPrompt}],
      };
    }

    // Se un modello ha finito le richieste del giorno si passa all'altro.
    // Con Google Search serve il modello full.
    final modelli = useGoogleSearch ? [_model] : [_model, _modelFast];
    final headers = await _headers();
    final encodedBody = jsonEncode(body);

    // Retry up to 3 attempts on transient failures (timeout / 429 / 503 / socket).
    // Exponential backoff: 1s, 2s.
    int delayMs = 1000;
    http.Response? lastResponse;
    String? lastErr;
    for (int attempt = 0; attempt < 3; attempt++) {
      try {
        final response = await http
            .post(_endpoint(modelli[attempt % modelli.length]),
                headers: headers, body: encodedBody)
            .timeout(Duration(seconds: timeoutSeconds));
        lastResponse = response;
        if (response.statusCode != 429 && response.statusCode != 503) {
          return _parseResponse(response);
        }
        debugPrint('[Gemini] chat rate-limited (${response.statusCode}), retry ${attempt + 1}/3');
      } on TimeoutException {
        lastErr = 'timeout';
        debugPrint('[Gemini] chat timeout, retry ${attempt + 1}/3');
      } on SocketException catch (e) {
        lastErr = 'socket: $e';
        debugPrint('[Gemini] chat socket error, retry ${attempt + 1}/3');
      } catch (e) {
        return AiResponse.error('Errore di rete: $e');
      }
      if (attempt < 2) {
        await Future.delayed(Duration(milliseconds: delayMs));
        delayMs *= 2;
      }
    }
    if (lastResponse != null) {
      return _parseResponse(lastResponse);
    }
    if (lastErr == 'timeout') {
      return AiResponse.error(
          'Il servizio AI non risponde. Verifica la connessione internet e riprova.');
    }
    return AiResponse.error('Nessuna connessione al servizio AI. Riprova tra poco.');
  }

  // ── Chat con ricerca web integrata ──
  Future<AiResponse> chatWithSearch({
    required List<Map<String, dynamic>> messages,
    required String userMessage,
    String? systemPrompt,
  }) async {
    final search = WebSearchService();
    String enrichedPrompt = systemPrompt ?? '';

    if (search.needsWebSearch(userMessage)) {
      final results = await search.search('$userMessage Italia 2026');
      if (results.isNotEmpty) {
        enrichedPrompt += '\n\n--- INFORMAZIONI DA INTERNET ---\n$results\n--- FINE ---\n'
            'Rispondi in modo aggiornato. Oggi è ${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}.';
      }
    }

    return chat(messages: messages, systemPrompt: enrichedPrompt);
  }

  // ── Analisi documento (immagine o PDF) ──
  static const _fileNonLetto =
      'Non sono riuscito a leggere questo file. Fai una foto nitida del documento, con tutta la pagina visibile, e caricala.';

  Future<AiResponse> analyzeDocument({
    required File imageFile,
    required String prompt,
    String? systemPrompt,
  }) async {
    try {
      final bytes = await imageFile.readAsBytes();
      final sizeMb = bytes.lengthInBytes / (1024 * 1024);
      final mimeType = tipoDaContenuto(bytes);
      debugPrint('[Gemini] analyzeDocument: tipo=$mimeType size=${sizeMb.toStringAsFixed(2)}MB');

      if (bytes.isEmpty) {
        return AiResponse.error('Il file è vuoto. Scaricalo di nuovo e riprova.');
      }
      if (mimeType == null) {
        return AiResponse.error('Questo tipo di file non si può leggere. Carica un PDF o una foto.');
      }
      // Gemini inline_data limit ≈ 20 MB (after base64). Reject early to avoid a 400.
      if (bytes.lengthInBytes > 18 * 1024 * 1024) {
        return AiResponse.error(
            'File troppo grande (${sizeMb.toStringAsFixed(1)} MB). Max 18 MB. Prova una foto più piccola o un PDF ridotto.');
      }

      var response = await _inviaDocumento(
          [(mimeType, bytes)], prompt, systemPrompt);

      // 400 = l'AI non riesce ad aprire il file così com'è: lo convertiamo
      // in immagini e riproviamo.
      if (response.statusCode == 400) {
        final immagini = await _comeImmagini(bytes, mimeType);
        if (immagini.isNotEmpty) {
          response = await _inviaDocumento(immagini, prompt, systemPrompt);
        }
        if (response.statusCode == 400) {
          final protetto = mimeType == 'application/pdf' &&
              String.fromCharCodes(bytes).contains('/Encrypt');
          return AiResponse.error(protetto
              ? 'Questo PDF è protetto da password. Aprilo, fai uno screenshot della pagina e carica lo screenshot.'
              : _fileNonLetto);
        }
      }
      return _parseResponse(response);
    } on TimeoutException {
      debugPrint('[Gemini] TimeoutException');
      return AiResponse.error('L\'analisi sta impiegando troppo. Controlla la connessione e riprova.');
    } on SocketException catch (e) {
      debugPrint('[Gemini] SocketException: $e');
      return AiResponse.error('Nessuna connessione internet.');
    } catch (e, st) {
      debugPrint('[Gemini] Exception: $e\n$st');
      return AiResponse.error(_fileNonLetto);
    }
  }

  Future<http.Response> _inviaDocumento(
    List<(String, Uint8List)> file,
    String prompt,
    String? systemPrompt,
  ) async {
    final expectsJson = prompt.toLowerCase().contains('json');
    final body = <String, dynamic>{
      'contents': [
        {
          'role': 'user',
          'parts': [
            for (final (mime, dati) in file)
              {
                'inline_data': {'mime_type': mime, 'data': base64Encode(dati)},
              },
            {'text': prompt},
          ],
        },
      ],
      'generationConfig': {
        'maxOutputTokens': 4096,
        if (expectsJson) 'responseMimeType': 'application/json',
      },
    };
    if (systemPrompt != null && systemPrompt.isNotEmpty) {
      body['systemInstruction'] = {
        'parts': [{'text': systemPrompt}],
      };
    }

    // Su 429 (limite) / 503 (sovraccarico) si riprova alternando i due modelli.
    final headers = await _headers();
    final encodedBody = jsonEncode(body);
    const modelli = [_model, _modelFast, _model];
    late http.Response response;
    int delayMs = 1500;
    for (int attempt = 0; attempt < modelli.length; attempt++) {
      response = await http
          .post(_endpoint(modelli[attempt]), headers: headers, body: encodedBody)
          .timeout(const Duration(seconds: 90));
      if (response.statusCode != 429 && response.statusCode != 503) break;
      if (attempt == modelli.length - 1) break;
      await Future.delayed(Duration(milliseconds: delayMs));
      delayMs *= 2;
    }

    debugPrint('[Gemini] status=${response.statusCode} bodyLen=${response.body.length}');
    if (response.statusCode != 200) {
      debugPrint('[Gemini] body: ${response.body.substring(0, response.body.length.clamp(0, 1500))}');
    }
    return response;
  }

  // Le pagine del PDF (massimo 4) o la foto, riscritte come PNG.
  Future<List<(String, Uint8List)>> _comeImmagini(
      Uint8List bytes, String mimeType) async {
    final immagini = <(String, Uint8List)>[];
    try {
      if (mimeType == 'application/pdf') {
        await for (final pagina in Printing.raster(Uint8List.fromList(bytes), dpi: 150)) {
          immagini.add(('image/png', await pagina.toPng()));
          if (immagini.length == 4) break;
        }
      } else {
        final codec = await ui.instantiateImageCodec(bytes,
            targetWidth: 1600, allowUpscaling: false);
        final frame = await codec.getNextFrame();
        final dati = await frame.image.toByteData(format: ui.ImageByteFormat.png);
        if (dati != null) immagini.add(('image/png', dati.buffer.asUint8List()));
      }
    } catch (e) {
      debugPrint('[Gemini] conversione non riuscita: $e');
    }
    return immagini;
  }

  // ── Chat con immagine allegata ──
  Future<AiResponse> chatWithImage({
    required File imageFile,
    required String text,
    String? systemPrompt,
  }) async {
    return analyzeDocument(
      imageFile: imageFile,
      prompt: text,
      systemPrompt: systemPrompt,
    );
  }

  // ── Helpers ──
  AiResponse _parseResponse(http.Response response) {
    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      // Gemini format: { candidates: [ { content: { parts: [ { text: "..." } ] } } ] }
      final candidates = json['candidates'] as List?;
      if (candidates == null || candidates.isEmpty) {
        final promptFeedback = json['promptFeedback'];
        final blockReason = promptFeedback?['blockReason'];
        if (blockReason != null) {
          return AiResponse.error('Contenuto bloccato dal filtro AI: $blockReason');
        }
        return AiResponse.error('Risposta vuota dal server (nessun candidate).');
      }
      final first = candidates.first as Map<String, dynamic>;
      final finishReason = first['finishReason'];
      final content = first['content'];
      final parts = content?['parts'] as List?;
      if (parts != null && parts.isNotEmpty) {
        final text = parts
            .whereType<Map>()
            .map((p) => p['text'] as String? ?? '')
            .where((t) => t.isNotEmpty)
            .join('\n');
        if (text.isNotEmpty) return AiResponse.success(text);
      }
      if (finishReason == 'SAFETY') {
        return AiResponse.error('Contenuto bloccato per motivi di sicurezza AI.');
      }
      if (finishReason == 'MAX_TOKENS') {
        return AiResponse.error('Risposta troncata (MAX_TOKENS). Prova con meno testo.');
      }
      return AiResponse.error('Risposta vuota (finishReason=$finishReason).');
    } else if (response.statusCode == 429) {
      return AiResponse.error('Servizio AI momentaneamente sovraccarico. Riprova tra 30 secondi.');
    } else if (response.statusCode == 503) {
      return AiResponse.error('Servizio AI temporaneamente non disponibile. Riprova tra qualche minuto.');
    } else {
      // L'utente non deve mai vedere codici o messaggi tecnici.
      debugPrint('[Gemini] errore ${response.statusCode}');
      return AiResponse.error(
          'Il servizio AI non è disponibile in questo momento. Riprova tra poco.');
    }
  }

}

// ---------------------------------------------------------------------------
// Modello risposta AI
// ---------------------------------------------------------------------------
class AiResponse {
  final bool isSuccess;
  final String text;
  final String? errorMessage;
  final String? ocrText;

  AiResponse._({required this.isSuccess, required this.text, this.errorMessage, this.ocrText});

  factory AiResponse.success(String text, {String? ocrText}) =>
      AiResponse._(isSuccess: true, text: text, ocrText: ocrText);

  factory AiResponse.error(String message) =>
      AiResponse._(isSuccess: false, text: '', errorMessage: message);

  Map<String, dynamic>? tryParseJson() {
    if (!isSuccess) return null;
    try {
      final start = text.indexOf('{');
      final end = text.lastIndexOf('}');
      if (start == -1 || end == -1 || end <= start) return null;
      return jsonDecode(text.substring(start, end + 1)) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }
}
