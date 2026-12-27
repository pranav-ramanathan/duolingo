part of 'dialogue.dart';

const _want = r'(?:quiero|quisiera|querria|me gustaria)';
const _can = r'(?:puedes?|podes|podrias?)';
const _serve = r'(?:poner|dar|traer|servir)';
const _service = '(?:pones?|das?|traes?|sirves?|servis|$_can $_serve)';
const _item = r'(?:por favor )?(?=(?:un|una|medio|dos|tres|seis|1) )';

// "Me puede traer" needs an item. "Quisiera" can also introduce an
// infinitive, e.g. "quisiera volver el domingo".
final _order = RegExp(
  '^(?:(?:$_want|queria)(?: comprar)?|para m[ií]|me $_service|'
  '$_can ${_serve}me|deme|dame|pongame|ponme|traigame|traeme) $_item',
);
final _groupOrder = RegExp(
  '^(?:queremos|quisieramos|nos $_service|$_can ${_serve}nos) $_item',
);
final _request = RegExp('^$_want ');
final _one = RegExp(r'^1 (?=(?:cafe|billete|cuarto)\b)');
final _pay = RegExp(r'^(?:quiero|prefiero) pagar (?=con tarjeta|en efectivo)');
final _card = RegExp(r'con tarjeta de (?:credito|debito)$');
final _sugar = RegExp(r'^(?:no quiero|sin nada de|nada de) azucar$');

const _regional = {
  'cafecito': 'cafe',
  'pasaje': 'billete',
  'boleto': 'billete',
  'metalico': 'efectivo',
  'fetas': 'lonchas',
  'rebanadas': 'lonchas',
};

String _paraphrase(String core, Turn turn) {
  var phrase = core.split(' ').map((w) => _regional[w] ?? w).join(' ');
  // A bare noun may be the answer to "What did you lose?". Only allow
  // service requests when this turn actually offers a polite order.
  if (turn._allowsOrders) {
    phrase = phrase.replaceFirst(_order, '');
    if (turn._allowsGroupOrders) phrase = phrase.replaceFirst(_groupOrder, '');
    phrase = phrase.replaceFirst(_one, 'un ');
  }
  if (_sugar.hasMatch(phrase)) return 'sin azucar';
  return phrase
      .replaceFirst(_request, 'quiero ')
      .replaceFirst(_card, 'con tarjeta')
      .replaceFirst(_pay, 'pago ');
}
