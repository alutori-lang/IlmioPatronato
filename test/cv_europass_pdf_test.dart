import 'dart:io';

import 'package:docflow_immigrati/features/strumenti/cv_europass_pdf.dart';
import 'package:flutter_test/flutter_test.dart';

// Per guardare i PDF: CV_OUT=<cartella> flutter test test/cv_europass_pdf_test.dart
void main() {
  const normale = CvDati(
    nome: 'Mario Rossi',
    dataNascita: '15/06/1985',
    luogoNascita: 'Lahore',
    nazionalita: 'Pakistana',
    cf: 'RSSMRA85H15Z236X',
    indirizzo: 'Via Roma 12, 43121 Parma',
    telefono: '+39 333 123 4567',
    email: 'mario.rossi@email.com',
    posizione: 'Operaio specializzato',
    linguaMadre: 'Pakistano (Urdu)',
    italiano: 'B1',
    patenti: ['B'],
    esperienze: [
      CvEsperienza('Muratore', 'Edilcasa SRL', '2020 - presente',
          'Costruzioni residenziali e ristrutturazioni edili.'),
      CvEsperienza('Magazziniere', 'Logistica Italia', '2017 - 2020',
          'Gestione del magazzino, uso del muletto, carico e scarico merci.'),
    ],
  );

  final lungo = CvDati(
    nome: 'Ștefan “Łukasz” Čorović — 😀',
    linguaMadre: 'Rumeno',
    italiano: 'A2',
    esperienze: List.generate(
      14,
      (i) => CvEsperienza('Operaio ${i + 1}', 'Azienda ${i + 1}',
          '01/2020 - 12/2020', 'Descrizione delle mansioni svolte • ' * 4),
    ),
  );

  const vuoto = CvDati(nome: 'Ali');

  for (var stile = 0; stile < nomiStiliEuropass.length; stile++) {
    test('${nomiStiliEuropass[stile]}: normale, lungo e vuoto', () async {
      for (final (nome, dati) in [
        ('normale', normale),
        ('lungo', lungo),
        ('vuoto', vuoto)
      ]) {
        final bytes = await cvEuropass(dati, stile).save();
        expect(bytes.length, greaterThan(800));
        final out = Platform.environment['CV_OUT'];
        if (out != null) {
          File('$out/europass_${stile}_$nome.pdf').writeAsBytesSync(bytes);
        }
      }
    });
  }
}
