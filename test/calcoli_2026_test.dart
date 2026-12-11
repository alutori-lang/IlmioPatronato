import 'package:docflow_immigrati/core/services/file_tipo.dart';
import 'package:docflow_immigrati/features/simulatore/calcoli_2026.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('IRPEF 2026: secondo scaglione al 33%', () {
    expect(irpefLorda(28000), closeTo(6440, 0.01));
    expect(irpefLorda(50000), closeTo(13700, 0.01));
    expect(irpefLorda(60000), closeTo(18000, 0.01));
  });

  test('contributi dipendente al 9,19%', () {
    expect(contributiInpsDipendente(22000), closeTo(2021.80, 0.01));
  });

  test('cuneo fiscale', () {
    expect(sommaEsenteCuneo(18000), closeTo(864, 0.01));
    expect(sommaEsenteCuneo(25000), 0);
    expect(ulterioreDetrazioneCuneo(25000), 1000);
    expect(ulterioreDetrazioneCuneo(36000), closeTo(500, 0.01));
  });

  test('NASpI: un anno di contributi = 6 mesi, non 24', () {
    expect(naspiPiano(1500, 52).length, 6);
    expect(naspiPiano(1500, 104).length, 12);
    expect(naspiPiano(1500, 208).length, 24);
  });

  test('NASpI: importo e riduzione dal sesto mese', () {
    expect(naspiImporto(1000), closeTo(750, 0.01));
    expect(naspiImporto(5000), naspiMassimale);
    final piano = naspiPiano(1000, 104);
    expect(piano[4].importo, closeTo(750, 0.01));
    expect(piano[5].importo, closeTo(727.50, 0.01));
    expect(piano[6].importo, closeTo(705.68, 0.01));
  });

  test('TFR: primo anno senza rivalutazione, poi 3% meno il 17%', () {
    final r = calcolaTfr(27000, 2);
    expect(r.quotaAnnua, closeTo(1865, 0.01));
    expect(r.anni.first.rivalutazione, 0);
    expect(r.anni.last.rivalutazione, closeTo(1865 * 0.03 * 0.83, 0.01));
    expect(r.netto, lessThan(r.lordo));
  });

  test('ISEE: scala e casa', () {
    expect(
      scalaIsee(
          componenti: 5,
          figliMinorenni: 3,
          figliSotto3: 1,
          genitoreSolo: false,
          disabile: false,
          entrambiLavorano: true),
      closeTo(2.85 + 0.20 + 0.30, 0.001),
    );
    expect(casaAbitazioneIsee(82500, 1), closeTo(20000, 0.01));
    expect(casaAbitazioneIsee(40000, 1), 0);
  });

  test('Assegno Unico: senza ISEE spetta il minimo', () {
    expect(auInterpola(auMinoreMax, auMinoreMin, 0), auMinoreMin);
    expect(auInterpola(auMinoreMax, auMinoreMin, 10000), auMinoreMax);
    expect(auInterpola(auMinoreMax, auMinoreMin, 60000), auMinoreMin);
  });

  test('ADI: soglia, importo e scala', () {
    expect(adiIseeMax, 10140);
    expect(adiImportoBase, closeTo(541.67, 0.01));
    expect(adiScala(minori: 3, disabili: 0, over60: 0, componenti: 5),
        closeTo(1 + 0.40 + 0.40, 0.001));
    expect(adiScala(minori: 0, disabili: 0, over60: 6, componenti: 7), 2.2);
  });

  test('importi letti dall\'AI', () {
    expect(importoDaAi('8500.00'), 8500);
    expect(importoDaAi(8500.5), 8500.5);
    expect(importoDaAi('8.500,50'), 8500.5);
    expect(importoDaAi('€ 17.000'), 17000);
    expect(importoDaAi('1.234.567'), 1234567);
    expect(importoDaAi('1309,18'), 1309.18);
    expect(importoDaAi(null), 0);
  });

  test('il tipo del file si riconosce dal contenuto', () {
    expect(tipoDaContenuto('%PDF-1.7 abcdefgh'.codeUnits), 'application/pdf');
    expect(tipoDaContenuto([0xFF, 0xD8, 0xFF, 0, 0, 0, 0, 0, 0, 0, 0, 0]), 'image/jpeg');
    expect(tipoDaContenuto([0, 0, 0, 24, ...'ftypheic'.codeUnits]), 'image/heic');
    expect(tipoDaContenuto('ciao a tutti quanti'.codeUnits), isNull);
  });

  test('NASpI: a 55 anni la riduzione parte dall\'8° mese', () {
    final giovane = naspiPiano(1000, 104);
    final over = naspiPiano(1000, 104, over55: true);
    expect(giovane[5].riduzione, closeTo(3, 0.001));
    expect(over[6].riduzione, 0);
    expect(over[7].riduzione, closeTo(3, 0.001));
    expect(over.length, giovane.length);
  });
}
