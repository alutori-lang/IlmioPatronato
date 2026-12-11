import 'package:flutter/material.dart';

import '../../config/constants.dart';

/// Lavori pronti da toccare (stesso elenco del Crea CV di PatronApp).
const categorieLavoro = <String, List<String>>{
  'Operaio / Produzione': ['Metalmeccanico', 'Carico e scarico merci', 'Confezionamento', 'Montaggio / Assemblaggio', 'Magazziniere', 'Addetto produzione', 'Mulettista'],
  'Ristorazione': ['Aiuto cuoco', 'Cuoco', 'Cameriere/a', 'Barista', 'Pizzaiolo', 'Lavapiatti', 'Pasticcere'],
  'Edilizia': ['Muratore', 'Imbianchino', 'Piastrellista', 'Carpentiere', 'Elettricista', 'Idraulico', 'Manovale'],
  'Pulizie / Servizi': ['Addetto/a pulizie', 'Colf', 'Stiratrice', 'Giardiniere', 'Portiere'],
  'Trasporti / Logistica': ['Autista', 'Corriere / Fattorino', 'Autista consegne', 'Autista mezzi pesanti'],
  'Commercio / Vendite': ['Commesso/a', 'Cassiere/a', 'Addetto vendite', 'Scaffalista', 'Visual merchandiser'],
  'Ufficio / Amministrazione': ['Segretaria/o', 'Receptionist', 'Data entry', 'Impiegato/a amministrativo', 'Contabile'],
  'Assistenza alla persona': ['Badante', 'OSS', 'Assistente domiciliare', 'Baby sitter', 'Educatore'],
  'Meccanica / Auto': ['Meccanico auto', 'Carrozziere', 'Gommista', 'Elettrauto'],
  'Agricoltura': ['Bracciante agricolo', 'Potatore', 'Operaio agricolo', 'Addetto serre'],
  'Sartoria / Tessile': ['Sarto/a', 'Stiratore/trice', 'Addetto confezioni', 'Tappezziere'],
  'Informatica / Digitale': ['Tecnico PC / Help desk', 'Web designer', 'Social media manager', 'Grafico'],
  'Sicurezza': ['Vigilante', 'Addetto sicurezza', 'Guardia giurata'],
  'Estetica / Benessere': ['Parrucchiere/a', 'Estetista', 'Massaggiatore'],
  'Artigianato': ['Falegname', 'Fabbro', 'Saldatore', 'Vetraio'],
};

/// Mansioni gia' scritte per categoria: l'utente puo' cambiarle.
const _descrizioni = <String, String>{
  'Operaio / Produzione': 'Lavoro in produzione, movimentazione e preparazione della merce, rispetto delle norme di sicurezza.',
  'Ristorazione': 'Servizio e preparazione in cucina o in sala, pulizia della postazione, rispetto delle norme igieniche.',
  'Edilizia': 'Lavori in cantiere, preparazione dei materiali, uso degli attrezzi e rispetto delle norme di sicurezza.',
  'Pulizie / Servizi': 'Pulizia e riordino degli ambienti, uso corretto dei prodotti, puntualita\' e cura.',
  'Trasporti / Logistica': 'Consegne e trasporto merci, carico e scarico, controllo dei documenti di viaggio.',
  'Commercio / Vendite': 'Assistenza ai clienti, gestione della cassa e sistemazione della merce.',
  'Ufficio / Amministrazione': 'Gestione di telefonate, documenti e archivio, inserimento dati al computer.',
  'Assistenza alla persona': 'Assistenza nella vita quotidiana, compagnia, preparazione dei pasti e cura della casa.',
  'Meccanica / Auto': 'Controllo, manutenzione e riparazione dei veicoli.',
  'Agricoltura': 'Lavori nei campi e nelle serre, raccolta e cura delle coltivazioni.',
  'Sartoria / Tessile': 'Cucito, stiratura e lavorazione dei tessuti con attenzione ai dettagli.',
  'Informatica / Digitale': 'Assistenza informatica e lavori digitali al computer.',
  'Sicurezza': 'Controllo degli accessi e sorveglianza di locali e persone.',
  'Estetica / Benessere': 'Trattamenti ai clienti, igiene degli strumenti e gestione degli appuntamenti.',
  'Artigianato': 'Lavorazione dei materiali, uso di macchine e attrezzi, montaggio.',
};

String descrizioneLavoro(String lavoro) {
  for (final c in categorieLavoro.entries) {
    if (c.value.contains(lavoro)) return _descrizioni[c.key] ?? '';
  }
  return '';
}

/// Si tocca la categoria, poi il lavoro.
class SceltaLavori extends StatefulWidget {
  final Set<String> selezionati;
  final ValueChanged<String> onTocca;
  const SceltaLavori({super.key, this.selezionati = const {}, required this.onTocca});

  @override
  State<SceltaLavori> createState() => _SceltaLavoriState();
}

class _SceltaLavoriState extends State<SceltaLavori> {
  String? _aperta;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final c in categorieLavoro.entries) ...[
        _riga(c.key, c.value.where(widget.selezionati.contains).length),
        if (_aperta == c.key)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: c.value.map(_lavoro).toList(),
            ),
          ),
      ],
    ]);
  }

  Widget _riga(String nome, int scelti) {
    final aperta = _aperta == nome;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _aperta = aperta ? null : nome),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: aperta ? AppColors.primary : Colors.grey.shade300),
        ),
        child: Row(children: [
          Expanded(child: Text(nome, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textDark))),
          if (scelti > 0)
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(8)),
              child: Text('$scelti', style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          Icon(aperta ? Icons.expand_less : Icons.expand_more, size: 20, color: AppColors.textLight),
        ]),
      ),
    );
  }

  Widget _lavoro(String l) {
    final scelto = widget.selezionati.contains(l);
    return GestureDetector(
      onTap: () => widget.onTocca(l),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: scelto ? AppColors.primary : AppColors.primary.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(scelto ? Icons.check : Icons.add, size: 15, color: scelto ? Colors.white : AppColors.primary),
          const SizedBox(width: 5),
          Flexible(
            child: Text(l, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: scelto ? Colors.white : AppColors.primary)),
          ),
        ]),
      ),
    );
  }
}
