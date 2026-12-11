/// Regole di calcolo 2026 usate dai simulatori.
/// Sono le stesse del sito (sbonus-web/content/parametri/2026.json): quando
/// cambia un valore va aggiornato in entrambi.
library;

import 'dart:math';

// ─────────────────────────── IRPEF ───────────────────────────

/// Scaglioni 2026 (L. 199/2025: il secondo passa dal 35% al 33%).
double irpefLorda(double imponibile) {
  if (imponibile <= 0) return 0;
  var tassa = min(imponibile, 28000.0) * 0.23;
  if (imponibile > 28000) tassa += (min(imponibile, 50000.0) - 28000) * 0.33;
  if (imponibile > 50000) tassa += (imponibile - 50000) * 0.43;
  return tassa;
}

/// Detrazione lavoro dipendente (art. 13 TUIR), anno intero.
double detrazioneLavoro(double reddito) {
  if (reddito <= 0) return 0;
  double d;
  if (reddito <= 15000) {
    d = 1955;
  } else if (reddito <= 28000) {
    d = 1910 + 1190 * ((28000 - reddito) / 13000);
  } else if (reddito <= 50000) {
    d = 1910 * ((50000 - reddito) / 22000);
  } else {
    d = 0;
  }
  if (reddito > 25000 && reddito <= 35000) d += 65;
  return d;
}

/// Detrazione per redditi da pensione.
double detrazionePensione(double reddito) {
  if (reddito <= 0) return 0;
  double d;
  if (reddito <= 8500) {
    d = 1955;
  } else if (reddito <= 28000) {
    d = 700 + 1255 * ((28000 - reddito) / 19500);
  } else if (reddito <= 50000) {
    d = 700 * ((50000 - reddito) / 22000);
  } else {
    d = 0;
  }
  if (reddito > 25000 && reddito <= 29000) d += 50;
  return d;
}

/// Cuneo fiscale: ulteriore detrazione fra 20.000 e 40.000 euro.
double ulterioreDetrazioneCuneo(double reddito) {
  if (reddito <= 20000 || reddito > 40000) return 0;
  if (reddito <= 32000) return 1000;
  return 1000 * ((40000 - reddito) / 8000);
}

/// Cuneo fiscale: somma esente in busta fino a 20.000 euro.
double sommaEsenteCuneo(double reddito) {
  if (reddito <= 0 || reddito > 20000) return 0;
  if (reddito <= 8500) return reddito * 0.071;
  if (reddito <= 15000) return reddito * 0.053;
  return reddito * 0.048;
}

/// Trattamento integrativo (ex bonus 100 euro), versione semplificata.
double trattamentoIntegrativo(double reddito) {
  if (reddito <= 0 || reddito > 28000) return 0;
  final lorda = irpefLorda(reddito);
  final detr = detrazioneLavoro(reddito);
  if (reddito <= 15000) return lorda > detr - 75 ? 1200 : 0;
  return detr > lorda ? min(1200.0, detr - lorda) : 0;
}

/// Contributi INPS a carico del dipendente: 9,19% + 1% oltre 56.224 euro.
double contributiInpsDipendente(double ral) =>
    ral * 0.0919 + max(0.0, ral - 56224) * 0.01;

// ─────────────────────────── NASpI ───────────────────────────

const double naspiSoglia = 1456.72;
const double naspiMassimale = 1584.70;
const double _settimanePerMese = 4.33;

double naspiImporto(double retribuzioneMensile) {
  final importo = retribuzioneMensile <= naspiSoglia
      ? retribuzioneMensile * 0.75
      : naspiSoglia * 0.75 + (retribuzioneMensile - naspiSoglia) * 0.25;
  return min(importo, naspiMassimale);
}

/// Il mese da cui parte la riduzione.
int naspiMeseCalo(bool over55) => over55 ? 8 : 6;

class MeseNaspi {
  final int mese;
  final double importo;

  /// Riduzione rispetto al primo mese, in percentuale.
  final double riduzione;
  const MeseNaspi(this.mese, this.importo, this.riduzione);
}

/// Durata = metà delle settimane di contributi (massimo 24 mesi).
/// Dal 6° mese (8° per chi ha almeno 55 anni) l'importo cala del 3% sul
/// mese precedente.
List<MeseNaspi> naspiPiano(double retribuzioneMensile, int settimane,
    {bool over55 = false}) {
  final inizioCalo = naspiMeseCalo(over55);
  final iniziale = naspiImporto(retribuzioneMensile);
  final mesiEsatti = min((settimane ~/ 2) / _settimanePerMese, 24.0);
  final interi = mesiEsatti.floor();
  final frazione = mesiEsatti - interi;
  // Meno di una settimana di resto non fa un mese in più.
  final totaleMesi = interi + (frazione > 0.2 ? 1 : 0);

  var corrente = iniziale;
  final piano = <MeseNaspi>[];
  for (var m = 1; m <= totaleMesi; m++) {
    if (m >= inizioCalo) corrente *= 0.97;
    final quota = m > interi ? frazione : 1.0;
    final riduzione = iniziale > 0 ? (1 - corrente / iniziale) * 100 : 0.0;
    piano.add(MeseNaspi(m, corrente * quota, riduzione));
  }
  return piano;
}

// ──────────────────────────── TFR ────────────────────────────

/// Inflazione ipotizzata per la rivalutazione.
const double tfrInflazione = 0.02;

class AnnoTfr {
  final int anno;
  final double quota;

  /// Rivalutazione al netto dell'imposta del 17%.
  final double rivalutazione;
  final double fondo;
  const AnnoTfr(this.anno, this.quota, this.rivalutazione, this.fondo);
}

class RisultatoTfr {
  final double quotaLorda;
  final double contributo;
  final double quotaAnnua;
  final List<AnnoTfr> anni;
  final double lordo;
  final double aliquotaMedia;
  final double tasse;
  double get netto => lordo - tasse;
  const RisultatoTfr(this.quotaLorda, this.contributo, this.quotaAnnua,
      this.anni, this.lordo, this.aliquotaMedia, this.tasse);
}

/// Art. 2120 c.c.: RAL / 13,5 meno 0,50%; rivalutazione 1,5% + 75% inflazione.
RisultatoTfr calcolaTfr(double ral, int anni) {
  final quotaLorda = ral / 13.5;
  final contributo = ral * 0.005;
  final quota = quotaLorda - contributo;
  const coefficiente = 0.015 + 0.75 * tfrInflazione;

  var fondo = 0.0;
  var rivalutazioni = 0.0;
  final dettaglio = <AnnoTfr>[];
  for (var a = 1; a <= anni; a++) {
    final rivalutazione = fondo * coefficiente * (1 - 0.17);
    rivalutazioni += rivalutazione;
    fondo += rivalutazione + quota;
    dettaglio.add(AnnoTfr(a, quota, rivalutazione, fondo));
  }

  // Tassazione separata: le rivalutazioni sono già state tassate.
  final base = max(0.0, fondo - rivalutazioni);
  final riferimento = anni > 0 ? base / anni * 12 : 0.0;
  final aliquota = riferimento > 0 ? irpefLorda(riferimento) / riferimento : 0.0;
  return RisultatoTfr(quotaLorda, contributo, quota, dettaglio, fondo, aliquota,
      base * aliquota);
}

// ─────────────────────────── ISEE ────────────────────────────

/// Scala di equivalenza ordinaria (DPCM 159/2013, allegato 1).
/// I figli sono stimati con il numero di figli minorenni.
double scalaIsee({
  required int componenti,
  required int figliMinorenni,
  required int figliSotto3,
  required bool genitoreSolo,
  required bool disabile,
  required bool entrambiLavorano,
}) {
  const base = [1.00, 1.57, 2.04, 2.46, 2.85];
  var scala = componenti <= 5
      ? base[max(componenti, 1) - 1]
      : 2.85 + (componenti - 5) * 0.35;

  if (figliMinorenni >= 5) {
    scala += 0.50;
  } else if (figliMinorenni == 4) {
    scala += 0.35;
  } else if (figliMinorenni == 3) {
    scala += 0.20;
  }
  // Maggiorazione unica per figli minorenni con genitori (o unico genitore) che lavorano.
  if (figliMinorenni > 0 && (entrambiLavorano || genitoreSolo)) {
    scala += figliSotto3 > 0 ? 0.30 : 0.20;
  }
  if (disabile) scala += 0.50;
  return scala;
}

/// Casa di abitazione: si toglie la franchigia e il resto vale per 2/3.
double casaAbitazioneIsee(double valoreNetto, int figli) {
  final franchigia = 52500.0 + max(0, figli - 2) * 2500;
  return max(0.0, valoreNetto - franchigia) * 2 / 3;
}

// ──────────────────────── Assegno Unico ──────────────────────

const double auIseeMin = 17468.51;
const double auIseeMax = 46582.71;
const double auMinoreMax = 203.80, auMinoreMin = 58.30;
const double auMaggiorenneMax = 99.10, auMaggiorenneMin = 29.10;
const double auTerzoFiglioMax = 99.10, auTerzoFiglioMin = 17.49;
const double auLavoroMax = 34.90, auLavoroMin = 0;
const double auDisabileNonAuto = 122.30;
const double auDisabileGrave = 110.60;
const double auDisabileMedia = 99.10;
const double auQuattroFigli = 150;

/// Importo che scende con l'ISEE. Senza ISEE (null o zero) spetta il minimo.
double auInterpola(double massimo, double minimo, double? isee) {
  if (isee == null || isee <= 0 || isee >= auIseeMax) return minimo;
  if (isee <= auIseeMin) return massimo;
  return massimo - (massimo - minimo) * ((isee - auIseeMin) / (auIseeMax - auIseeMin));
}

// ──────────────────── Assegno di Inclusione ──────────────────

const double adiIseeMax = 10140;

/// 6.500 euro l'anno.
const double adiImportoBase = 6500 / 12;

/// Scala di equivalenza ADI (D.L. 48/2023).
double adiScala({
  required int minori,
  required int disabili,
  required int over60,
  required int componenti,
}) {
  var scala = 1.0;
  scala += disabili * 0.50;
  scala += over60 * 0.40;
  final altriAdulti = max(0, componenti - 1 - disabili - over60 - minori);
  // Il +0,40 per carichi di cura spetta a un solo adulto.
  if (minori > 0 && altriAdulti > 0) scala += 0.40;
  scala += min(minori, 2) * 0.15 + max(0, minori - 2) * 0.10;
  return min(scala, disabili > 0 ? 2.3 : 2.2);
}

/// Importo come lo scrive l'AI: 8500, "8500.50", "8.500,50", "€ 8.500".
/// Il punto non va tolto alla cieca: 8500.00 diventava 850000.
double importoDaAi(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  var s = v.toString().replaceAll(RegExp(r'[^0-9,.\-]'), '');
  final virgola = s.lastIndexOf(',');
  final punto = s.lastIndexOf('.');
  if (virgola >= 0 && punto >= 0) {
    s = virgola > punto
        ? s.replaceAll('.', '').replaceAll(',', '.')
        : s.replaceAll(',', '');
  } else if (virgola >= 0) {
    s = s.indexOf(',') == virgola ? s.replaceAll(',', '.') : s.replaceAll(',', '');
  } else if (RegExp(r'^-?\d{1,3}(\.\d{3})+$').hasMatch(s)) {
    s = s.replaceAll('.', '');
  }
  return double.tryParse(s) ?? 0;
}
