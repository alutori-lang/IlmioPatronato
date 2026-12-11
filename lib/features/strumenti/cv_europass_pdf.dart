// I quattro stili Europass del Crea CV.
//
// I font standard del PDF coprono solo il Latin-1: un carattere fuori tabella
// fa fallire tutto il documento, quindi il testo passa da [soloLatin1].

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

const nomiStiliEuropass = [
  'Europass Classico',
  'Europass Nuovo',
  'Europass Blu',
  'Europass Colonna',
];

class CvEsperienza {
  final String ruolo, azienda, periodo, descrizione;
  const CvEsperienza(this.ruolo, this.azienda, this.periodo, this.descrizione);
}

class CvDati {
  final String nome, dataNascita, luogoNascita, nazionalita, cf, indirizzo;
  final String telefono, email, posizione, linguaMadre, italiano;
  final List<CvEsperienza> esperienze;
  final List<String> patenti;
  final pw.ImageProvider? foto;

  const CvDati({
    required this.nome,
    this.dataNascita = '',
    this.luogoNascita = '',
    this.nazionalita = '',
    this.cf = '',
    this.indirizzo = '',
    this.telefono = '',
    this.email = '',
    this.posizione = '',
    this.linguaMadre = '',
    this.italiano = '',
    this.esperienze = const [],
    this.patenti = const [],
    this.foto,
  });
}

/// Toglie o traduce i caratteri che il PDF non sa scrivere.
String soloLatin1(String s) {
  const cambi = {
    '‘': "'", '’': "'", '“': '"', '”': '"',
    '–': '-', '—': '-', '•': '-', '…': '...',
    '€': 'EUR',
    'ă': 'a', 'ą': 'a', 'ā': 'a', 'ć': 'c', 'č': 'c', 'đ': 'd', 'ď': 'd',
    'ę': 'e', 'ě': 'e', 'ē': 'e', 'ğ': 'g', 'ı': 'i', 'ī': 'i', 'İ': 'I',
    'ł': 'l', 'Ł': 'L', 'ń': 'n', 'ň': 'n', 'ō': 'o', 'ő': 'o', 'ř': 'r',
    'ś': 's', 'š': 's', 'ş': 's', 'ș': 's', 'Ś': 'S', 'Š': 'S', 'Ş': 'S',
    'Ș': 'S', 'ť': 't', 'ţ': 't', 'ț': 't', 'Ț': 'T', 'Ţ': 'T', 'ū': 'u',
    'ű': 'u', 'ů': 'u', 'ź': 'z', 'ż': 'z', 'ž': 'z', 'Ž': 'Z', 'Č': 'C',
    'Ć': 'C', 'Đ': 'D', 'Ă': 'A',
  };
  final out = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    final nuovo = cambi[c];
    if (nuovo != null) {
      out.write(nuovo);
    } else if (r <= 0xFF) {
      out.write(c);
    }
  }
  return out.toString();
}

final _blu = PdfColor.fromHex('#0E4194');
final _bluChiaro = PdfColor.fromHex('#E8EEF8');
const _grigio = PdfColors.grey700;
const _privacy =
    'Autorizzo il trattamento dei miei dati personali ai sensi del D.Lgs. 196/03 e del GDPR (UE) 2016/679.';

pw.Document cvEuropass(CvDati d, int variante) {
  switch (variante) {
    case 1:
      return _nuovo(d, testataBlu: false);
    case 2:
      return _nuovo(d, testataBlu: true);
    case 3:
      return _colonna(d);
    default:
      return _classico(d);
  }
}

// ── Pezzi comuni ──

pw.Widget _t(String s,
        {double size = 10,
        PdfColor color = PdfColors.black,
        bool bold = false,
        bool italic = false,
        pw.TextAlign? align,
        double spazio = 0}) =>
    pw.Text(
      soloLatin1(s),
      textAlign: align,
      style: pw.TextStyle(
        fontSize: size,
        color: color,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        fontStyle: italic ? pw.FontStyle.italic : pw.FontStyle.normal,
        letterSpacing: spazio,
      ),
    );

String _indirizzo(CvDati d) => d.indirizzo
    .split(',')
    .map((p) => p.trim())
    .where((p) => p.isNotEmpty)
    .join(', ');

List<(String, String)> _contatti(CvDati d) => [
      if (_indirizzo(d).isNotEmpty) ('Indirizzo', _indirizzo(d)),
      if (d.telefono.isNotEmpty) ('Telefono', d.telefono),
      if (d.email.isNotEmpty) ('E-mail', d.email),
    ];

List<(String, String)> _anagrafica(CvDati d) => [
      if (d.dataNascita.isNotEmpty) ('Data di nascita', d.dataNascita),
      if (d.luogoNascita.isNotEmpty) ('Luogo di nascita', d.luogoNascita),
      if (d.nazionalita.isNotEmpty) ('Cittadinanza', d.nazionalita),
      if (d.cf.isNotEmpty) ('Codice fiscale', d.cf),
    ];

pw.Widget _coppia((String, String) c, {double size = 9.5, PdfColor? colore}) =>
    pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.RichText(
        text: pw.TextSpan(
          style: pw.TextStyle(fontSize: size, color: colore ?? PdfColors.black),
          children: [
            pw.TextSpan(
                text: '${c.$1}: ',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.TextSpan(text: soloLatin1(c.$2)),
          ],
        ),
      ),
    );

bool _haItaliano(CvDati d) =>
    d.italiano.isNotEmpty && d.linguaMadre.toLowerCase() != 'italiano';

/// La tabella di autovalutazione delle lingue, tipica dell'Europass.
pw.Widget _tabellaLingue(CvDati d) {
  pw.Widget cella(String s, {bool titolo = false, PdfColor? fondo}) =>
      pw.Container(
        color: fondo,
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 4),
        alignment: pw.Alignment.center,
        child: _t(s,
            size: titolo ? 7.5 : 9,
            bold: titolo,
            color: titolo ? _blu : PdfColors.black,
            align: pw.TextAlign.center),
      );
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
        columnWidths: const {
          0: pw.FlexColumnWidth(1.3),
          1: pw.FlexColumnWidth(1),
          2: pw.FlexColumnWidth(1),
          3: pw.FlexColumnWidth(1.1),
          4: pw.FlexColumnWidth(1.1),
          5: pw.FlexColumnWidth(1),
        },
        children: [
          pw.TableRow(
            decoration: pw.BoxDecoration(color: _bluChiaro),
            children: [
              for (final s in [
                'Lingua',
                'Ascolto',
                'Lettura',
                'Interazione orale',
                'Produzione orale',
                'Scrittura'
              ])
                cella(s, titolo: true),
            ],
          ),
          pw.TableRow(children: [
            cella('Italiano'),
            for (var i = 0; i < 5; i++) cella(d.italiano),
          ]),
        ],
      ),
      pw.SizedBox(height: 3),
      _t(
          'Livelli: A1/A2 utente base - B1/B2 utente autonomo - C1/C2 utente avanzato '
          '(Quadro comune europeo di riferimento per le lingue)',
          size: 7,
          italic: true,
          color: PdfColors.grey600),
    ],
  );
}

pw.Widget _foto(CvDati d, double w, double h) => pw.Container(
      width: w,
      height: h,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400, width: 0.7),
        image: pw.DecorationImage(image: d.foto!, fit: pw.BoxFit.cover),
      ),
    );

pw.Widget _piede() => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 18),
      child: _t(_privacy, size: 7.5, italic: true, color: PdfColors.grey500),
    );

// ── 1. Classico: etichette a sinistra, riga verticale, contenuto a destra ──

const _larghezzaEtichette = 135.0;

pw.Widget _riga(String etichetta, pw.Widget contenuto,
        {bool titolo = false, double sotto = 4}) =>
    pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(
          width: _larghezzaEtichette,
          padding: const pw.EdgeInsets.only(right: 10, top: 1),
          alignment: pw.Alignment.topRight,
          child: _t(titolo ? etichetta.toUpperCase() : etichetta,
              size: titolo ? 9.5 : 8.5,
              color: _blu,
              bold: titolo,
              align: pw.TextAlign.right),
        ),
        pw.Expanded(
          child: pw.Container(
            padding: pw.EdgeInsets.only(left: 10, bottom: sotto),
            decoration: pw.BoxDecoration(
              border: pw.Border(left: pw.BorderSide(color: _blu, width: 0.8)),
            ),
            child: contenuto,
          ),
        ),
      ],
    );

pw.Widget _titoloClassico(String s) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 10),
      child: _riga(
        s,
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 5),
          child: pw.Container(height: 0.8, color: _blu),
        ),
        titolo: true,
      ),
    );

pw.Document _classico(CvDati d) {
  final doc = pw.Document();
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(32, 32, 36, 32),
    build: (_) => [
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.SizedBox(
            width: _larghezzaEtichette - 10,
            child: _t('europass',
                size: 24, bold: true, color: _blu, align: pw.TextAlign.right),
          ),
          _t('Curriculum Vitae', size: 13, color: _blu),
        ],
      ),
      pw.SizedBox(height: 6),
      pw.Container(height: 2.5, color: _blu),
      pw.SizedBox(height: 12),
      _riga(
        'INFORMAZIONI PERSONALI',
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _t(d.nome, size: 18, bold: true, color: _blu),
                  pw.SizedBox(height: 6),
                  for (final c in _contatti(d)) _coppia(c),
                  if (_anagrafica(d).isNotEmpty) pw.SizedBox(height: 4),
                  for (final c in _anagrafica(d)) _coppia(c),
                ],
              ),
            ),
            if (d.foto != null) ...[pw.SizedBox(width: 10), _foto(d, 75, 95)],
          ],
        ),
        titolo: true,
        sotto: 6,
      ),
      if (d.posizione.isNotEmpty) ...[
        pw.SizedBox(height: 8),
        _riga('Posizione per la quale si concorre',
            _t(d.posizione, size: 12, bold: true)),
      ],
      if (d.esperienze.isNotEmpty) ...[
        _titoloClassico('Esperienza professionale'),
        for (final e in d.esperienze)
          _riga(
            e.periodo,
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _t(e.ruolo, size: 11, bold: true, color: _blu),
                if (e.azienda.isNotEmpty) _t(e.azienda, size: 9.5, color: _grigio),
                if (e.descrizione.isNotEmpty) _t(e.descrizione, size: 9.5),
              ],
            ),
            sotto: 9,
          ),
      ],
      _titoloClassico('Competenze personali'),
      if (d.linguaMadre.isNotEmpty)
        _riga('Lingua madre', _t(d.linguaMadre), sotto: 8),
      if (_haItaliano(d))
        _riga('Altre lingue', _tabellaLingue(d), sotto: 8),
      if (d.patenti.isNotEmpty)
        _riga('Patente di guida', _t(d.patenti.join(', ')), sotto: 6),
      _riga('', _piede()),
    ],
  ));
  return doc;
}

// ── 2 e 3. Formato nuovo: sezioni a tutta larghezza ──

pw.Widget _titoloNuovo(String s) => pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(top: 14, bottom: 8),
      padding: const pw.EdgeInsets.only(bottom: 3),
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _blu, width: 1.2)),
      ),
      child: _t(s.toUpperCase(), size: 11, bold: true, color: _blu, spazio: 0.8),
    );

List<pw.Widget> _esperienzeNuovo(CvDati d) => [
      for (final e in d.esperienze)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 9),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (e.periodo.isNotEmpty) _t(e.periodo, size: 8.5, color: _grigio),
              pw.SizedBox(height: 1),
              _t(e.ruolo.toUpperCase(), size: 10.5, bold: true),
              if (e.azienda.isNotEmpty) _t(e.azienda, size: 9.5, italic: true),
              if (e.descrizione.isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 3),
                  child: _t(e.descrizione, size: 9.5),
                ),
            ],
          ),
        ),
    ];

pw.Document _nuovo(CvDati d, {required bool testataBlu}) {
  final chiaro = testataBlu ? PdfColors.white : PdfColors.black;
  final testata = pw.Container(
    width: double.infinity,
    color: testataBlu ? _blu : null,
    padding: testataBlu ? const pw.EdgeInsets.all(16) : pw.EdgeInsets.zero,
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (d.foto != null) ...[_foto(d, 72, 90), pw.SizedBox(width: 16)],
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _t(d.nome, size: 22, bold: true, color: testataBlu ? PdfColors.white : _blu),
              pw.SizedBox(height: 7),
              for (final c in [..._anagrafica(d), ..._contatti(d)])
                _coppia(c, size: 9, colore: chiaro),
            ],
          ),
        ),
        pw.SizedBox(width: 10),
        _t('europass', size: 15, bold: true, color: testataBlu ? PdfColors.white : _blu),
      ],
    ),
  );

  final doc = pw.Document();
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(36),
    build: (_) => [
      testata,
      if (d.posizione.isNotEmpty) ...[
        _titoloNuovo('Posizione desiderata'),
        _t(d.posizione, size: 11, bold: true),
      ],
      if (d.esperienze.isNotEmpty) ...[
        _titoloNuovo('Esperienza lavorativa'),
        ..._esperienzeNuovo(d),
      ],
      _titoloNuovo('Competenze linguistiche'),
      if (d.linguaMadre.isNotEmpty) _coppia(('Lingua madre', d.linguaMadre)),
      if (_haItaliano(d)) ...[pw.SizedBox(height: 6), _tabellaLingue(d)],
      if (d.patenti.isNotEmpty) ...[
        _titoloNuovo('Patente di guida'),
        _t(d.patenti.join(', ')),
      ],
      _piede(),
    ],
  ));
  return doc;
}

// ── 4. Colonna laterale con contatti, percorso a destra ──

pw.Document _colonna(CvDati d) {
  const larghezza = 180.0;

  pw.Widget titoletto(String s) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
        child: _t(s.toUpperCase(), size: 9, bold: true, color: _blu, spazio: 0.8),
      );

  pw.Widget voce((String, String) c) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 6),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _t(c.$1, size: 7.5, color: _grigio),
            _t(c.$2, size: 9),
          ],
        ),
      );

  final doc = pw.Document();
  doc.addPage(pw.MultiPage(
    pageTheme: pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(20, 30, 30, 30),
      buildBackground: (_) => pw.FullPage(
        ignoreMargins: true,
        child: pw.Row(children: [
          pw.Container(width: larghezza + 20, color: _bluChiaro),
          pw.Expanded(child: pw.SizedBox()),
        ]),
      ),
    ),
    build: (_) => [
      pw.Partitions(children: [
        pw.Partition(
          width: larghezza,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _t('europass', size: 20, bold: true, color: _blu),
              pw.SizedBox(height: 14),
              if (d.foto != null) _foto(d, 100, 126),
              if (_contatti(d).isNotEmpty) titoletto('Contatti'),
              for (final c in _contatti(d)) voce(c),
              if (_anagrafica(d).isNotEmpty) titoletto('Dati personali'),
              for (final c in _anagrafica(d)) voce(c),
              if (d.patenti.isNotEmpty) ...[
                titoletto('Patente di guida'),
                _t(d.patenti.join(', '), size: 9),
              ],
            ],
          ),
        ),
        pw.Partition(
          child: pw.Padding(
            padding: const pw.EdgeInsets.only(left: 22),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _t('Curriculum Vitae', size: 10, color: _grigio),
                pw.SizedBox(height: 3),
                _t(d.nome, size: 22, bold: true, color: _blu),
                if (d.posizione.isNotEmpty) ...[
                  pw.SizedBox(height: 4),
                  _t(d.posizione, size: 11, bold: true),
                ],
                if (d.esperienze.isNotEmpty) ...[
                  _titoloNuovo('Esperienza lavorativa'),
                  ..._esperienzeNuovo(d),
                ],
                _titoloNuovo('Competenze linguistiche'),
                if (d.linguaMadre.isNotEmpty)
                  _coppia(('Lingua madre', d.linguaMadre)),
                if (_haItaliano(d)) ...[
                  pw.SizedBox(height: 6),
                  _tabellaLingue(d),
                ],
                _piede(),
              ],
            ),
          ),
        ),
      ]),
    ],
  ));
  return doc;
}
