import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'dex_analyzer.dart';

void main() => runApp(const GhostApp());

const smaliChannel = MethodChannel('free_ghost_x/smali');

const bg = Color(0xFF070A12), panel = Color(0xFF111827), neon = Color(0xFF00F5B0), violet = Color(0xFFB56CFF);

class GhostApp extends StatelessWidget {
  const GhostApp({super.key});
  @override Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false, title: 'FREE GHOST X v2',
    theme: ThemeData.dark(useMaterial3: true).copyWith(
      scaffoldBackgroundColor: bg, colorScheme: const ColorScheme.dark(primary: neon, secondary: violet, surface: panel),
      appBarTheme: const AppBarTheme(backgroundColor: bg, foregroundColor: neon),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: panel, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
    ),
    home: const AnalyzerHome(),
  );
}

class AnalyzerHome extends StatefulWidget { const AnalyzerHome({super.key}); @override State<AnalyzerHome> createState()=>_AnalyzerHomeState(); }
class _AnalyzerHomeState extends State<AnalyzerHome> {
  AnalysisReport? report; bool busy=false; String query=''; String error='';
  List<(String, Uint8List)> dexData=[];
  List<Map<String, dynamic>> dexClasses=[];
  String? selectedDex; bool loadingClasses=false;
  Future<void> pickApk() async {
    final f=await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions:['apk'], withData:true);
    if(f==null || f.files.single.bytes==null) return;
    setState(() { busy=true; error=''; report=null; dexData=[]; dexClasses=[]; selectedDex=null; });
    try {
      final bytes=f.files.single.bytes!;
      final archive=ZipDecoder().decodeBytes(bytes, verify:true);
      final dexEntries=archive.files.where((e)=>e.isFile && RegExp(r'(^|/)classes\d*\.dex$').hasMatch(e.name)).toList();
      if(dexEntries.isEmpty) throw Exception('لم يتم العثور على classes.dex داخل الملف.');
      final analyzer=DexAnalyzer();
      final parsedDex=dexEntries.map((e)=>(e.name, Uint8List.fromList(e.content as List<int>))).toList();
      final result=analyzer.analyze(parsedDex);
      dexData=parsedDex;
      result.fileName=f.files.single.name;
      setState(()=>report=result);
    } catch(e) { setState(()=>error='تعذر تحليل الملف: $e'); }
    finally { if(mounted) setState(()=>busy=false); }
  }
  Future<void> loadClasses((String, Uint8List) dex) async {
    setState(() { loadingClasses=true; selectedDex=dex.$1; dexClasses=[]; });
    try {
      final rows=await smaliChannel.invokeListMethod<dynamic>('listClasses', {'dex':dex.$2});
      if(!mounted)return;
      setState(()=>dexClasses=(rows??[]).cast<Map>().map((m)=>Map<String,dynamic>.from(m)).toList());
    } catch(e) {
      if(mounted) setState(()=>error='تعذر استخراج قائمة الأصناف: $e');
    } finally { if(mounted)setState(()=>loadingClasses=false); }
  }
  Future<void> showSmali(String descriptor) async {
    (String, Uint8List)? dex;
    for (final item in dexData) {
      if (item.$1 == selectedDex) { dex = item; break; }
    }
    if (dex == null) return;
    try {
      final smali=await smaliChannel.invokeMethod<String>('disassembleClass', {'dex':dex.$2,'classDescriptor':descriptor});
      if(!mounted)return;
      showModalBottomSheet(context:context,isScrollControlled:true,backgroundColor:panel,builder:(ctx)=>DraggableScrollableSheet(
        expand:false,initialChildSize:.88,builder:(ctx,scroll)=>Column(children:[
          Padding(padding:const EdgeInsets.all(12),child:Row(children:[Expanded(child:Text(descriptor,style:const TextStyle(color:neon,fontWeight:FontWeight.bold))),IconButton(onPressed:()=>Clipboard.setData(ClipboardData(text:smali??'')),icon:const Icon(Icons.copy))])),
          Expanded(child:SingleChildScrollView(controller:scroll,child:SelectableText(smali??'لا يوجد محتوى Smali',style:const TextStyle(fontFamily:'monospace',fontSize:11)))),
        ])));
    } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('فشل التفكيك: $e'))); }
  }
  Future<void> export(String ext) async {
    final r=report; if(r==null)return;
    final content=ext=='json'?const JsonEncoder.withIndent('  ').convert(r.toJson()):ext=='html'?r.toHtml():r.toText();
    await SharePlus.instance.share(ShareParams(files:[XFile.fromData(Uint8List.fromList(utf8.encode(content)),name:'FREE_GHOST_X_report.$ext',mimeType:ext=='json'?'application/json':ext=='html'?'text/html':'text/plain')],text:'FREE GHOST X v2 report'));
  }
  @override Widget build(BuildContext context) {
    final r=report;
    final filtered=r?.findings.where((x)=>('$x').toLowerCase().contains(query.toLowerCase())).toList()??[];
    return Scaffold(appBar:AppBar(title:const Text('FREE GHOST X  //  v2.0',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1.2)),centerTitle:true),
      body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
        Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF142B35),Color(0xFF211633)]),borderRadius:BorderRadius.circular(18),border:Border.all(color:neon.withOpacity(.45))),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('DEX DEEP SCANNER',style:TextStyle(color:neon,fontSize:21,fontWeight:FontWeight.bold)),
            const SizedBox(height:6),const Text('تحليل ساكن محلي • متعدد DEX • أدلة قابلة للمراجعة'),
            const SizedBox(height:16),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:busy?null:pickApk,icon:const Icon(Icons.upload_file),label:Text(busy?'جارٍ التحليل...':'اختيار ملف APK'))),
          ])),
        const SizedBox(height:12),
        if(busy) const LinearProgressIndicator(color:neon),
        if(error.isNotEmpty) _panel(Text(error,style:const TextStyle(color:Colors.redAccent))),
        if(r!=null)...[
          Row(children:[_metric('DEX', '${r.dexCount}'),_metric('Classes','${r.classCount}'),_metric('Methods','${r.methodCount}')]),
          const SizedBox(height:12),
          _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('نتائج الفحص',style:TextStyle(color:neon,fontWeight:FontWeight.bold,fontSize:18)),
            Text(r.fileName,style:const TextStyle(color:Colors.white70)),
            const SizedBox(height:10),
            TextField(onChanged:(v)=>setState(()=>query=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'ابحث في المؤشرات والأدلة...')),
            const SizedBox(height:8),
            if(filtered.isEmpty) const Text('لا توجد مؤشرات مطابقة.'),
            ...filtered.map((f)=>Container(margin:const EdgeInsets.only(top:8),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(10),border:Border.all(color:violet.withOpacity(.35))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Row(children:[Expanded(child:Text(f.title,style:const TextStyle(color:neon,fontWeight:FontWeight.bold))),Text('${f.score}/100',style:const TextStyle(color:violet,fontWeight:FontWeight.bold))]),
              const SizedBox(height:6),Text(f.method,style:const TextStyle(fontFamily:'monospace',fontSize:11,color:Colors.white70)),
              Text(f.evidence,style:const TextStyle(fontSize:12)),
            ]))),
          ])),
          const SizedBox(height:12),
          _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('مستكشف الأصناف و Smali',style:TextStyle(color:neon,fontWeight:FontWeight.bold,fontSize:18)),
            const SizedBox(height:8),
            Wrap(spacing:8,children:dexData.map((d)=>OutlinedButton(
              onPressed:loadingClasses?null:()=>loadClasses(d),
              style:OutlinedButton.styleFrom(foregroundColor:selectedDex==d.$1?neon:Colors.white70),
              child:Text(d.$1),
            )).toList()),
            if(loadingClasses) const LinearProgressIndicator(color:neon),
            if(selectedDex!=null) Text('${dexClasses.length} صنف في $selectedDex',style:const TextStyle(color:Colors.white70)),
            ...dexClasses.take(400).map((c)=>ListTile(
              dense:true,contentPadding:EdgeInsets.zero,
              leading:const Icon(Icons.code,color:violet),
              title:Text('${c['type']}',style:const TextStyle(fontFamily:'monospace',fontSize:12)),
              subtitle:Text('${(c['methods'] as List?)?.length??0} دالة',style:const TextStyle(fontSize:11)),
              trailing:const Icon(Icons.chevron_right,color:neon),
              onTap:()=>showSmali('${c['type']}'),
            )),
            if(dexClasses.length>400) Text('يتم عرض أول 400 صنف لتقليل استهلاك الذاكرة.'),
          ])),
          const SizedBox(height:12),
          _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('تصدير التقرير',style:TextStyle(color:neon,fontWeight:FontWeight.bold)),
            Wrap(spacing:8,children:['txt','json','html'].map((e)=>OutlinedButton(onPressed:()=>export(e),child:Text(e.toUpperCase()))).toList()),
            OutlinedButton.icon(onPressed:()=>Clipboard.setData(ClipboardData(text:r.toText())),icon:const Icon(Icons.copy),label:const Text('نسخ التقرير')),
          ])),
        ] else if(!busy && error.isEmpty) _panel(const Text('اختر APK لبدء الفحص. تتم قراءة الملف محلياً ولا يتم تشغيل التطبيق المفحوص.')),
        const SizedBox(height:12),
        _panel(const Text('تنبيه الدقة: الدرجات مؤشرات ترجيح وليست احتمالات إحصائية. وجود Billing أو كلمات مثل premium وحده لا يثبت وجود اشتراك فعّال. يجب مراجعة الأدلة وسياق الدالة. هذا محلل ساكن ولا يتجاوز التوقيع أو التشفير أو الحماية.')),
      ])),
    );
  }
  Widget _panel(Widget child)=>Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(14),border:Border.all(color:Colors.white10)),child:child);
  Widget _metric(String label,String value)=>Expanded(child:Container(margin:const EdgeInsets.only(right:6),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(12)),child:Column(children:[Text(value,style:const TextStyle(color:neon,fontSize:20,fontWeight:FontWeight.bold)),Text(label,style:const TextStyle(color:Colors.white70))])));
}
