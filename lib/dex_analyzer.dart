import 'dart:convert';
import 'dart:typed_data';

class Finding {
  final String title, method, evidence;
  final int score;
  Finding(this.title,this.score,this.method,this.evidence);
  Map<String,dynamic> toJson()=>{'title':title,'score':score,'method':method,'evidence':evidence};
  @override String toString()=>'${title} ${method} ${evidence}';
}
class AnalysisReport {
  String fileName='';
  int dexCount=0,classCount=0,methodCount=0;
  final List<Finding> findings=[];
  final List<String> strings=[];
  Map<String,dynamic> toJson()=>{'file':fileName,'dexCount':dexCount,'classCount':classCount,'methodCount':methodCount,'findings':findings.map((e)=>e.toJson()).toList(),'strings':strings.take(2000).toList(),'note':'Heuristic static evidence scores; not calibrated probabilities.'};
  String toText(){ final b=StringBuffer(); b.writeln('FREE GHOST X v2'); b.writeln('File: $fileName'); b.writeln('DEX: $dexCount | Classes: $classCount | Methods: $methodCount\n'); for(final f in findings){ b.writeln('[${f.score}/100] ${f.title}'); b.writeln(f.method); b.writeln('${f.evidence}\n'); } b.writeln('Scores are heuristic evidence rankings, not probabilities. Static analysis only.'); return b.toString(); }
  String toHtml()=>'<html><meta charset="utf-8"><body style="background:#070a12;color:#eaf7f4;font-family:monospace"><h1 style="color:#00f5b0">FREE GHOST X v2</h1><p>${_esc(fileName)} — DEX $dexCount / Classes $classCount / Methods $methodCount</p>${findings.map((f)=>'<section style="border:1px solid #b56cff;padding:12px;margin:8px"><b>${_esc(f.title)} — ${f.score}/100</b><pre>${_esc(f.method)}\n${_esc(f.evidence)}</pre></section>').join()}<p>Heuristic evidence scores, not probabilities.</p></body></html>';
}
String _esc(String s)=>s.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;');

class DexAnalyzer {
  AnalysisReport analyze(List<(String,Uint8List)> dexes) {
    final r=AnalysisReport()..dexCount=dexes.length;
    for(final item in dexes) {
      final dex=_Dex(item.$2);
      r.classCount+=dex.classCount;
      r.methodCount+=dex.methodCount;
      r.strings.addAll(dex.strings);
      r.findings.addAll(dex.findings);
    }
    r.findings.sort((a,b)=>b.score.compareTo(a.score));
    return r;
  }
}
class _Dex {
  final Uint8List b; late final ByteData d=ByteData.sublistView(b);
  final List<String> strings=[]; final List<String> types=[]; final List<String> methods=[];
  int classCount=0,methodCount=0; final List<Finding> findings=[];
  _Dex(this.b) { if(b.length<112 || ascii.decode(b.sublist(0,4),allowInvalid:true)!='dex\n') throw FormatException('ملف DEX غير صالح');
    final size=_u32(56), off=_u32(60); for(var i=0;i<size;i++) strings.add(_str(_u32(off+i*4)));
    final ts=_u32(64),to=_u32(68); for(var i=0;i<ts;i++) types.add(strings[_u32(to+i*4)]);
    final ms=_u32(88),mo=_u32(92); for(var i=0;i<ms;i++){final p=mo+i*8; methods.add('${types[_u16(p)]}->${strings[_u32(p+4)]}');}
    classCount=_u32(96); final co=_u32(100); for(var i=0;i<classCount;i++) _class(_u32(co+i*32+24));
  }
  int _u16(int o)=>d.getUint16(o,Endian.little); int _u32(int o)=>d.getUint32(o,Endian.little);
  int _uleb(_Cursor c){var v=0,s=0,x; do{x=b[c.p++];v|=(x&127)<<s;s+=7;}while((x&128)!=0 && s<35);return v;}
  String _str(int off){final c=_Cursor(off);_uleb(c);final start=c.p;while(c.p<b.length && b[c.p]!=0)c.p++;return utf8.decode(b.sublist(start,c.p),allowMalformed:true);}
  void _class(int dataOff) {
    if(dataOff==0||dataOff>=b.length)return;
    final c=_Cursor(dataOff);_uleb(c);_uleb(c);final sf=_uleb(c),inf=_uleb(c);_uleb(c);_uleb(c);
    for(var i=0;i<sf+inf;i++){_uleb(c);_uleb(c);}
    var direct=_uleb(c),virt=_uleb(c);
    for(var i=0;i<direct+virt;i++){
      _uleb(c); _uleb(c); final codeOff=_uleb(c); methodCount++;
      if(codeOff>0) _code(codeOff);
    }
  }
  void _code(int off) {
    if(off+16>b.length)return;
    final ins=_u32(off+12); final start=off+16; final end=start+ins*2; if(end>b.length)return;
    final usedStrings=<String>{}; final calls=<String>{}; var p=start;
    while(p<end) {
      final op=b[p]; final width=_width(op);
      if(op==0x1a && p+4<=end){final ix=_u16(p+2);if(ix<strings.length)usedStrings.add(strings[ix]);}
      if(op==0x1b && p+6<=end){final ix=_u32(p+2);if(ix<strings.length)usedStrings.add(strings[ix]);}
      if([0x6e,0x6f,0x70,0x71,0x72,0x74,0x75,0x76,0x77,0x78].contains(op)&&p+4<=end){final ix=_u16(p+2);if(ix<methods.length)calls.add(methods[ix]);}
      p+=width*2;
    }
    if(usedStrings.isEmpty && calls.isEmpty)return;
    final blob=(usedStrings.join(' ')+' '+calls.join(' ')).toLowerCase();
    final billing=calls.where((x)=>x.toLowerCase().contains('billingclient')||x.toLowerCase().contains('launchbillingflow')||x.toLowerCase().contains('queryproductdetails')||x.toLowerCase().contains('acknowledgepurchase')||x.toLowerCase().contains('consumeasync')).toList();
    final sub=RegExp(r'subscription|subs|renew|trial|billingperiod|purchase_token').allMatches(blob).length;
    final purchase=RegExp(r'purchase|billing|productdetails|launchbillingflow|acknowledgepurchase|consumeasync').allMatches(blob).length;
    final owner=calls.isEmpty?'DEX method':'${calls.first}';
    if(purchase>0) findings.add(Finding('مؤشرات مسار شراء',_score(25+purchase*12+billing.length*12),owner,'استدعاءات: ${billing.take(6).join(', ')} | strings: ${usedStrings.where((s)=>RegExp(r'purchase|billing|product',caseSensitive:false).hasMatch(s)).take(8).join(', ')}'));
    if(sub>0) findings.add(Finding('مؤشرات اشتراك',_score(20+sub*15+billing.length*8),owner,'كلمات/مراجع اشتراك ضمن نفس code_item: ${usedStrings.where((s)=>RegExp(r'subscription|subs|renew|trial|period',caseSensitive:false).hasMatch(s)).take(8).join(', ')} | Billing calls: ${billing.take(5).join(', ')}'));
    if(RegExp(r'admob|interstitial|rewarded|loadad|showad',caseSensitive:false).hasMatch(blob)) findings.add(Finding('مؤشرات إعلانات',65,owner,'مراجع أو strings في الدالة: ${(usedStrings.where((s)=>RegExp(r'admob|interstitial|rewarded|loadad|showad',caseSensitive:false).hasMatch(s))).take(8).join(', ')}'));
  }
  int _score(int x)=>x.clamp(1,99).toInt();
  int _width(int op) {
    if(op==0x00)return 1;
    if([0x01,0x04,0x07,0x21,0x7b,0x7c,0x7d,0x7e,0x7f,0x80,0x81,0x82,0x83,0x84,0x85,0x86,0x87,0x88,0x89,0x8a,0x8b,0x8c,0x8d,0x8e,0x8f].contains(op))return 1;
    if([0x02,0x05,0x08,0x13,0x15,0x16,0x19,0x1a,0x1c,0x1f,0x20,0x22,0x23,0x29,0x2d,0x2e,0x32,0x33,0x34,0x35,0x36,0x37,0x38,0x39,0x3a,0x3b,0x3c,0x3d,0x44,0x45,0x46,0x47,0x48,0x49,0x4a,0x4b,0x4c,0x4d,0x4e,0x4f,0x50,0x51,0x52,0x53,0x54,0x55,0x56,0x57,0x58,0x59,0x5a,0x5b,0x5c,0x5d,0x5e,0x5f,0x60,0x61,0x62,0x63,0x64,0x65,0x66,0x67,0x68,0x69,0x6a,0x6b,0x6c,0x6d,0x6e,0x6f,0x70,0x71,0x72,0x73,0x74,0x75,0x76,0x77,0x78,0xfa,0xfb,0xfc,0xfd].contains(op))return 2;
    if([0x03,0x06,0x09,0x14,0x17,0x1b,0x24,0x25,0x26,0x2a,0x2b,0x2c,0xfe,0xff].contains(op))return 3;
    return 1;
  }
}
class _Cursor {int p;_Cursor(this.p);}
