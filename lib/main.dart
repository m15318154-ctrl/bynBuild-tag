import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const LastNightApp());

class LastNightApp extends StatelessWidget {
  const LastNightApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false, title: 'THE LAST NIGHT',
    theme: ThemeData.dark(useMaterial3: true).copyWith(
      scaffoldBackgroundColor: const Color(0xFF080B0D),
      colorScheme: const ColorScheme.dark(primary: Color(0xFFB9C6C2), secondary: Color(0xFF8D252B)),
    ),
    home: const GamePage(),
  );
}

class GamePage extends StatefulWidget {
  const GamePage({super.key});
  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> with WidgetsBindingObserver {
  static const int size = 9;
  final Random _random = Random();
  late List<List<int>> map;
  int px=1, py=1, mx=7, my=7, floor=1, notes=0, batteries=3, health=100;
  int seed=1, steps=0, best=1;
  bool started=false, gameOver=false, paused=false, monsterNear=false;
  String message='الصمت هنا ليس طبيعيًا...';
  Timer? timer;
  SharedPreferences? prefs;
  DateTime lastMove=DateTime.now();
  @override
  void initState() {
    super.initState(); WidgetsBinding.instance.addObserver(this);
    _load();
  }
  Future<void> _load() async {
    prefs=await SharedPreferences.getInstance();
    floor=prefs!.getInt('floor')??1; px=prefs!.getInt('px')??1; py=prefs!.getInt('py')??1;
    notes=prefs!.getInt('notes')??0; batteries=prefs!.getInt('batteries')??3;
    health=prefs!.getInt('health')??100; best=prefs!.getInt('best')??1;
    seed=prefs!.getInt('seed')??DateTime.now().millisecondsSinceEpoch;
    _makeMap();
    if(mounted) setState((){});
  }
  void _makeMap() {
    final r=Random(seed+floor*7919);
    map=List.generate(size, (y)=>List.generate(size,(x)=>(x==0||y==0||x==size-1||y==size-1)?1:0));
    // Random walls with guaranteed open central route.
    for(int i=0;i<18;i++){
      final x=1+r.nextInt(7), y=1+r.nextInt(7);
      if((x==1&&y==1)||(x==7&&y==7)) continue;
      map[y][x]=1;
    }
    // Ensure a traversable L-shaped route to the exit.
    for(int x=1;x<=7;x++) { map[1][x]=0; map[7][x]=0; }
    for(int y=1;y<=7;y++) { map[y][7]=0; map[y][1]=0; }
    map[1][1]=2; map[7][7]=3;
    px=px.clamp(1,7); py=py.clamp(1,7);
    if(map[py][px]==1){px=1;py=1;}
    mx=7;my=1;
  }
  Future<void> _save() async {
    final p=prefs; if(p==null)return;
    await p.setInt('floor',floor); await p.setInt('px',px); await p.setInt('py',py);
    await p.setInt('notes',notes); await p.setInt('batteries',batteries);
    await p.setInt('health',health); await p.setInt('best',max(best,floor));
    await p.setInt('seed',seed);
  }
  void _start() {
    if(gameOver){_newRun();}
    setState(()=>started=true);
    timer?.cancel();
    timer=Timer.periodic(const Duration(milliseconds:650),(_)=>_tick());
    _save();
  }
  void _newRun(){
    floor=1;px=1;py=1;notes=0;batteries=3;health=100;steps=0;
    seed=DateTime.now().millisecondsSinceEpoch;gameOver=false;paused=false;
    _makeMap(); _save();
  }
  void _tick(){
    if(!started||paused||gameOver)return;
    // The presence follows more often as the player advances.
    if(steps%2==0){
      final dx=px-mx,dy=py-my;
      if(dx.abs()>dy.abs()) mx+=dx.sign;
      else my+=dy.sign;
      if(map[my][mx]==1){ if(dx.abs()>dy.abs()) my+=(dy==0?1:dy.sign); else mx+=(dx==0?1:dx.sign); }
      if(mx==px&&my==py){health-=18;message='هناك شيء أمسك بك! ابتعد عن الظلام.'; if(health<=0)_end();}
      monsterNear=(mx-px).abs()+(my-py).abs()<=2;
    }
    if(steps>0&&steps%18==0&&batteries>0){batteries--;message='ضوء المصباح يضعف...';}
    setState((){}); _save();
  }
  void _move(int dx,int dy){
    if(!started||paused||gameOver)return;
    final nx=px+dx,ny=py+dy;
    if(nx<1||ny<1||nx>7||ny>7||map[ny][nx]==1){setState(()=>message='طريق مسدود. ابحث عن ممر آخر.');return;}
    setState((){
      px=nx;py=ny;steps++;
      if(map[ny][nx]==3){floor++;best=max(best,floor);seed+=floor*13;_makeMap();message='وصلت إلى ممر أعمق... الطابق $floor';}
      else if(map[ny][nx]==2){notes++;map[ny][nx]=0;message='وجدت قصاصة غامضة. ($notes)';}
      else if(_random.nextInt(13)==0){batteries=min(8,batteries+1);message='وجدت بطارية للمصباح.';}
      else if(_random.nextInt(9)==0){message='سمعت خطوات خلف الجدار.';}
      monsterNear=(mx-px).abs()+(my-py).abs()<=2;
    });
    _save();
  }
  void _useLight(){
    if(!started||paused||gameOver)return;
    if(batteries>0){setState((){batteries--;message='أضاء المصباح المكان للحظة. تحرك بسرعة.';});}
    else setState(()=>message='لا توجد بطارية. لا تعتمد على الضوء.');
    _save();
  }
  void _end(){gameOver=true;started=false;timer?.cancel();message='انطفأ كل شيء... وصلت إلى الطابق $floor.';_save();}
  @override
  void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.paused||state==AppLifecycleState.detached){_save();}}
  @override
  void dispose(){timer?.cancel();WidgetsBinding.instance.removeObserver(this);_save();super.dispose();}

  @override
  Widget build(BuildContext context){
    return Scaffold(body: SafeArea(child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(18,14,18,8),child:Row(children:[
        const Expanded(child:Text('THE LAST NIGHT',style:TextStyle(letterSpacing:3,fontSize:18,fontWeight:FontWeight.w800))),
        Text('الطابق $floor',style:const TextStyle(color:Color(0xFFB9C6C2))),
        const SizedBox(width:12),IconButton(onPressed:()=>setState(()=>paused=!paused),icon:Icon(paused?Icons.play_arrow:Icons.pause))
      ])),
      Padding(padding:const EdgeInsets.symmetric(horizontal:18),child:Row(children:[
        _stat(Icons.favorite,'$health'),_stat(Icons.battery_full,'$batteries'),_stat(Icons.description,'$notes'),
        const Spacer(),Text('الأفضل $best',style:const TextStyle(color:Colors.white54,fontSize:12))
      ])),
      const SizedBox(height:12),
      Expanded(child:Center(child:AspectRatio(aspectRatio:1,child:CustomPaint(
        painter:MazePainter(map:map,px:px,py:py,mx:mx,my:my,near:monsterNear,active:started&&!paused&&!gameOver),
        child: !started||paused||gameOver?Container(color: const Color(0xDD050708),child:Center(child:Padding(
          padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
            Text(gameOver?'انتهت هذه المحاولة':paused?'متوقف مؤقتًا':'لا أحد يسمعك هنا',
              textAlign:TextAlign.center,style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold,letterSpacing:1)),
            const SizedBox(height:10),Text(gameOver?'حاول مرة أخرى واحتفظ بتقدمك في الجولة القادمة.':paused?'تقدمك محفوظ تلقائيًا.':'اعثر على الممر التالي. لا تدع الشيء الذي يتبعك يقترب.',
              textAlign:TextAlign.center,style:const TextStyle(color:Colors.white60)),
            const SizedBox(height:18),FilledButton(onPressed:gameOver?_start:_start,child:Text(gameOver?'محاولة جديدة':paused?'متابعة':'ابدأ اللعب')),
          ])))):null,
      )))),
      Padding(padding:const EdgeInsets.symmetric(horizontal:18,vertical:8),child:Text(message,textAlign:TextAlign.center,style:TextStyle(color:monsterNear?const Color(0xFFE06B70):Colors.white60,fontSize:13))),
      Padding(padding:const EdgeInsets.fromLTRB(22,4,22,18),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
        Column(children:[_padButton(Icons.keyboard_arrow_up,()=>_move(0,-1)),Row(children:[
          _padButton(Icons.keyboard_arrow_left,()=>_move(-1,0)),
          const SizedBox(width:42,height:42),
          _padButton(Icons.keyboard_arrow_right,()=>_move(1,0))]),
          _padButton(Icons.keyboard_arrow_down,()=>_move(0,1))]),
        Column(children:[
          _actionButton(Icons.flashlight_on,'المصباح',_useLight),
          const SizedBox(height:10),
          _actionButton(Icons.save,'حفظ الآن',_save),
          const SizedBox(height:10),
          _actionButton(Icons.refresh,'إعادة',()=>showDialog(context:context,builder:(c)=>AlertDialog(
            title:const Text('بدء جولة جديدة؟'),content:const Text('سيتم تصفير تقدم الجولة الحالية.'),
            actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('إلغاء')),
              FilledButton(onPressed:(){Navigator.pop(c);setState((){_newRun();started=false;});},child:const Text('ابدأ من جديد'))])))),
        ])
      ]))
    ])));
  }
  Widget _stat(IconData icon,String value)=>Padding(padding:const EdgeInsets.only(right:16),child:Row(children:[Icon(icon,size:16,color:Colors.white54),const SizedBox(width:5),Text(value)]));
  Widget _padButton(IconData icon,VoidCallback action)=>Padding(padding:const EdgeInsets.all(3),child: SizedBox(width:46,height:42,child:Material(color:const Color(0xFF1B2427),borderRadius:BorderRadius.circular(12),child:InkWell(onTap:action,borderRadius:BorderRadius.circular(12),child:Icon(icon,size:30))))));
  Widget _actionButton(IconData icon,String label,VoidCallback action)=>SizedBox(width:112,child:OutlinedButton.icon(onPressed:action,icon:Icon(icon,size:17),label:Text(label,style:const TextStyle(fontSize:12))));
}

class MazePainter extends CustomPainter{
  final List<List<int>> map;final int px,py,mx,my;final bool near,active;
  MazePainter({required this.map,required this.px,required this.py,required this.mx,required this.near,required this.active});
  @override
  void paint(Canvas canvas,Size size){
    final cell=size.width/9;
    final bg=Paint()..color=const Color(0xFF0B1012);canvas.drawRect(Offset.zero&size,bg);
    for(int y=0;y<9;y++)for(int x=0;x<9;x++){
      final rect=Rect.fromLTWH(x*cell,y*cell,cell-1,cell-1);
      final p=Paint()..color=map[y][x]==1?const Color(0xFF263034):const Color(0xFF11191B);
      canvas.drawRect(rect,p);
      if(map[y][x]==2){canvas.drawCircle(rect.center,cell*.12,Paint()..color=const Color(0xFFB7A36C));}
      if(map[y][x]==3){canvas.drawRect(rect.deflate(cell*.28),Paint()..color=const Color(0xFF55776A));}
    }
    // Restrict visibility to a flashlight-like radius.
    final light=Paint()..color=const Color(0xFFDBE5D9).withOpacity(.95);
    canvas.drawCircle(Offset((px+.5)*cell,(py+.5)*cell),cell*.19,light);
    final glow=Paint()..shader=RadialGradient(colors:[const Color(0xFFB6C9B5).withOpacity(.22),Colors.transparent]).createShader(
      Rect.fromCircle(center:Offset((px+.5)*cell,(py+.5)*cell),radius:cell*(active?2.2:1.2)));
    canvas.drawCircle(Offset((px+.5)*cell,(py+.5)*cell),cell*(active?2.2:1.2),glow);
    if(active&&near){final m=Paint()..color=const Color(0xFF9D3038);canvas.drawCircle(Offset((mx+.5)*cell,(my+.5)*cell),cell*.2,m);}
    final player=Paint()..color=const Color(0xFFE0E6DF);
    canvas.drawCircle(Offset((px+.5)*cell,(py+.5)*cell),cell*.14,player);
    final border=Paint()..color=const Color(0xFF465256)..style=PaintingStyle.stroke..strokeWidth=2;
    canvas.drawRect(Offset.zero&size,border);
  }
  @override
  bool shouldRepaint(covariant MazePainter old)=>true;
}
