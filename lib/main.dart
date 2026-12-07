import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const AzizeWeatherApp());

const navy = Color(0xFF071B36);
const blue = Color(0xFF1479D5);
const cyan = Color(0xFF53D6E8);

class AzizeWeatherApp extends StatelessWidget {
  const AzizeWeatherApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Azize Weather', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, brightness: Brightness.dark, scaffoldBackgroundColor: navy,
      colorScheme: ColorScheme.fromSeed(seedColor: cyan, brightness: Brightness.dark)),
    home: const WeatherHome());
}

class Place {
  final String name, country;
  final double lat, lon;
  const Place(this.name, this.country, this.lat, this.lon);
  String get label => country.isEmpty ? name : '$name, $country';
}

class WeatherData {
  final double temp, feels, humidity, wind, rain, uv;
  final int code;
  final List<dynamic> hourlyTime, hourlyTemp, hourlyCode, dailyTime, dailyMax, dailyMin, dailyCode;
  WeatherData(Map<String,dynamic> j)
    : temp=(j['current']?['temperature_2m']??0).toDouble(),
      feels=(j['current']?['apparent_temperature']??0).toDouble(),
      humidity=(j['current']?['relative_humidity_2m']??0).toDouble(),
      wind=(j['current']?['wind_speed_10m']??0).toDouble(),
      rain=(j['current']?['precipitation']??0).toDouble(),
      code=(j['current']?['weather_code']??0) as int,
      uv=((j['daily']?['uv_index_max'] as List?)?.first??0).toDouble(),
      hourlyTime=j['hourly']?['time']??[],
      hourlyTemp=j['hourly']?['temperature_2m']??[],
      hourlyCode=j['hourly']?['weather_code']??[],
      dailyTime=j['daily']?['time']??[],
      dailyMax=j['daily']?['temperature_2m_max']??[],
      dailyMin=j['daily']?['temperature_2m_min']??[],
      dailyCode=j['daily']?['weather_code']??[];
}

String condition(int c) {
  if(c==0) return 'Clear sky';
  if(c<=2) return 'Partly cloudy';
  if(c==3) return 'Overcast';
  if(c<=48) return 'Foggy';
  if(c<=57) return 'Drizzle';
  if(c<=67) return 'Rain';
  if(c<=77) return 'Snow';
  if(c<=82) return 'Rain showers';
  if(c<=86) return 'Snow showers';
  if(c>=95) return 'Thunderstorm';
  return 'Cloudy';
}
IconData weatherIcon(int c) {
  if(c==0) return Icons.wb_sunny_rounded;
  if(c<=2) return Icons.wb_cloudy_rounded;
  if(c<=48) return Icons.cloud_rounded;
  if(c<=67 || (c>=80 && c<=82)) return Icons.grain_rounded;
  if(c<=77 || c<=86) return Icons.ac_unit_rounded;
  if(c>=95) return Icons.thunderstorm_rounded;
  return Icons.cloud;
}

class WeatherHome extends StatefulWidget {
  const WeatherHome({super.key});
  @override State<WeatherHome> createState()=>_WeatherHomeState();
}
class _WeatherHomeState extends State<WeatherHome> with TickerProviderStateMixin {
  Place place=const Place('Parachinar','Pakistan',33.899,70.100);
  WeatherData? data;
  Map<String,dynamic>? air;
  bool loading=true, soundOn=false;
  String error='', language='English';
  List<Place> saved=[];
  final search=TextEditingController();
  final player=AudioPlayer();
  late final AnimationController pulse=AnimationController(vsync:this,duration:const Duration(seconds:3))..repeat(reverse:true);
  @override void initState(){super.initState(); loadSaved(); load();}
  @override void dispose(){pulse.dispose();player.dispose();search.dispose();super.dispose();}
  Future<void> loadSaved() async {
    final p=await SharedPreferences.getInstance();
    final raw=p.getStringList('saved')??[];
    if(mounted)setState(()=>saved=raw.map((s){final a=s.split('|');return Place(a[0],a[1],double.parse(a[2]),double.parse(a[3]));}).toList());
  }
  Future<void> savePlaces() async {
    final p=await SharedPreferences.getInstance();
    await p.setStringList('saved',saved.map((x)=>'${x.name}|${x.country}|${x.lat}|${x.lon}').toList());
  }
  Future<void> load() async {
    setState(() { loading=true; error=''; });
    try {
      final uri=Uri.https('api.open-meteo.com','/v1/forecast',{
        'latitude':'${place.lat}','longitude':'${place.lon}',
        'current':'temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,wind_speed_10m',
        'hourly':'temperature_2m,precipitation_probability,weather_code',
        'daily':'weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,precipitation_probability_max',
        'forecast_days':'7','timezone':'auto'});
      final response=await http.get(uri).timeout(const Duration(seconds:15));
      if(response.statusCode!=200) throw Exception('Weather service returned ${response.statusCode}');
      final w=WeatherData(jsonDecode(response.body));
      final aUri=Uri.https('air-quality-api.open-meteo.com','/v1/air-quality',{'latitude':'${place.lat}','longitude':'${place.lon}','current':'us_aqi,european_aqi,pm2_5,pm10'});
      final a=await http.get(aUri).timeout(const Duration(seconds:12));
      if(mounted) setState(() { data=w; air=a.statusCode==200 ? jsonDecode(a.body)['current'] : null; loading=false; });
    } catch(e){if(mounted) setState(() { error='Could not load weather. Check your internet connection and try again.'; loading=false; });}
  }
  Future<void> locate() async {
    try {
      var perm=await Geolocator.checkPermission();
      if(perm==LocationPermission.denied) perm=await Geolocator.requestPermission();
      if(perm==LocationPermission.denied || perm==LocationPermission.deniedForever) throw Exception('Location permission not granted');
      final p=await Geolocator.getCurrentPosition();
      final u=Uri.https('geocoding-api.open-meteo.com','/v1/reverse',{'latitude':'${p.latitude}','longitude':'${p.longitude}','language':'en','format':'json'});
      final r=await http.get(u); final j=jsonDecode(r.body);
      final x=(j['results'] as List?)?.first;
      if(x!=null) changePlace(Place(x['name']??'My location',x['country']??'',p.latitude,p.longitude));
      else changePlace(Place('My location','',p.latitude,p.longitude));
    }catch(e){if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));}
  }
  void changePlace(Place p){setState(()=>place=p);load();}
  Future<List<Place>> findPlaces(String q) async {
    if(q.trim().length<2)return [];
    final u=Uri.https('geocoding-api.open-meteo.com','/v1/search',{'name':q,'count':'20','language':'en','format':'json'});
    final r=await http.get(u).timeout(const Duration(seconds:12));
    if(r.statusCode!=200)return [];
    final list=(jsonDecode(r.body)['results'] as List?)??[];
    return list.map((x)=>Place(x['name']??'',x['country']??'',(x['latitude'] as num).toDouble(),(x['longitude'] as num).toDouble())).toList();
  }
  void showSearch(){
    showModalBottomSheet(context:context,isScrollControlled:true,backgroundColor:const Color(0xFF102B4B),builder:(ctx){
      List<Place> results=[]; bool busy=false;
      return StatefulBuilder(builder:(ctx,setModal)=>Padding(padding:EdgeInsets.only(left:20,right:20,top:20,bottom:MediaQuery.of(ctx).viewInsets.bottom+20),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Find any city worldwide',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
        const SizedBox(height:12),
        TextField(controller:search,decoration:InputDecoration(hintText:'City, country or region',prefixIcon:const Icon(Icons.search),filled:true,fillColor:Colors.white10,border:OutlineInputBorder(borderRadius:BorderRadius.circular(16))),onChanged:(v)async{setModal(()=>busy=true);try{final found=await findPlaces(v);setModal(()=>{results=found,busy=false});}catch(_){setModal(()=>busy=false);}}),
        if(busy)const LinearProgressIndicator(),
        SizedBox(height:300,child:ListView(children:results.map((p)=>ListTile(leading:const Icon(Icons.location_city),title:Text(p.name),subtitle:Text(p.country),onTap:(){Navigator.pop(ctx);search.clear();changePlace(p);})).toList()))
      ])));
    });
  }
  void toggleSaved(){
    setState(()=>saved.any((p)=>p.lat==place.lat&&p.lon==place.lon)?saved.removeWhere((p)=>p.lat==place.lat&&p.lon==place.lon):saved.add(place));
    savePlaces();
  }
  Future<void> toggleSound() async {
    try {
      if(soundOn){await player.stop();setState(()=>soundOn=false);}
      else {await player.setReleaseMode(ReleaseMode.loop);await player.play(AssetSource('sounds/rain.mp3'));setState(()=>soundOn=true);}
    }catch(_){setState(()=>soundOn=false);if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Add licensed rain.mp3 to assets/sounds to enable nature audio.')));}
  }
  @override Widget build(BuildContext context){
    final w=data;
    final c=w?.code??2;
    return Scaffold(
      appBar:AppBar(backgroundColor:Colors.transparent,title:Row(children:[Container(width:38,height:38,decoration:BoxDecoration(gradient:const LinearGradient(colors:[cyan,blue]),borderRadius:BorderRadius.circular(13)),child:const Icon(Icons.wb_sunny_rounded,color:Colors.white)),const SizedBox(width:10),const Text('Azize Weather',style:TextStyle(fontWeight:FontWeight.w800))]),actions:[
        IconButton(tooltip:'Search city',onPressed:showSearch,icon:const Icon(Icons.search)),
        IconButton(tooltip:'Use my location',onPressed:locate,icon:const Icon(Icons.my_location)),
        PopupMenuButton<String>(onSelected:(v)=>setState(()=>language=v),itemBuilder:(_)=>['English','پښتو','دری'].map((x)=>PopupMenuItem(value:x,child:Text(x))).toList(),icon:const Icon(Icons.translate))
      ]),
      body:RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.fromLTRB(18,8,18,30),children:[
        if(loading)const LinearProgressIndicator(),
        if(error.isNotEmpty)Card(color:Colors.red.withOpacity(.12),child:ListTile(leading:const Icon(Icons.cloud_off),title:Text(error),trailing:IconButton(onPressed:load,icon:const Icon(Icons.refresh)))),
        if(w!=null)...[
          Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(place.name,style:const TextStyle(fontSize:26,fontWeight:FontWeight.bold)),Text(place.country,style:TextStyle(color:Colors.white.withOpacity(.65)))])),IconButton(onPressed:toggleSaved,icon:Icon(saved.any((p)=>p.lat==place.lat&&p.lon==place.lon)?Icons.favorite:Icons.favorite_border,color:Colors.pinkAccent))]),
          const SizedBox(height:12),
          AnimatedBuilder(animation:pulse,builder:(context,child)=>Transform.translate(offset:Offset(0,-5*pulse.value),child:child),child:Container(padding:const EdgeInsets.all(24),decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[const Color(0xFF1769AA),const Color(0xFF102B4B),navy]),borderRadius:BorderRadius.circular(30),border:Border.all(color:Colors.white12)),child:Column(children:[
            Icon(weatherIcon(c),size:86,color:const Color(0xFFFFD76A)),
            Text('${w.temp.round()}°',style:const TextStyle(fontSize:76,fontWeight:FontWeight.w200)),
            Text(condition(c),style:const TextStyle(fontSize:21,fontWeight:FontWeight.w600)),
            Text('Feels like ${w.feels.round()}°',style:TextStyle(color:Colors.white.withOpacity(.7))),
            const SizedBox(height:16),const Text('LIVE WEATHER • OPEN-METEO',style:TextStyle(fontSize:10,letterSpacing:2,color:cyan))
          ]))),
          const SizedBox(height:18),
          const SectionTitle('Weather details'),
          GridView.count(crossAxisCount:2,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),mainAxisSpacing:10,crossAxisSpacing:10,childAspectRatio:1.8,children:[
            Metric(Icons.water_drop,'Humidity','${w.humidity.round()}%'),
            Metric(Icons.air,'Wind','${w.wind.toStringAsFixed(1)} km/h'),
            Metric(Icons.umbrella,'Precipitation','${w.rain.toStringAsFixed(1)} mm'),
            Metric(Icons.wb_twilight,'UV index',w.uv.toStringAsFixed(1)),
            Metric(Icons.thermostat,'Feels like','${w.feels.round()}°C'),
            Metric(Icons.air_rounded,'Air quality',air?['us_aqi']?.toString()??'—'),
          ]),
          const SizedBox(height:20),const SectionTitle('Next hours'),
          SizedBox(height:125,child:ListView.builder(scrollDirection:Axis.horizontal,itemCount:w.hourlyTime.length>24?24:w.hourlyTime.length,itemBuilder:(ctx,i)=>Container(width:78,margin:const EdgeInsets.only(right:9),padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:Colors.white.withOpacity(.07),borderRadius:BorderRadius.circular(18)),child:Column(mainAxisAlignment:MainAxisAlignment.spaceAround,children:[Text(i==0?'Now':DateFormat('ha').format(DateTime.parse(w.hourlyTime[i]))),Icon(weatherIcon(w.hourlyCode[i]),color:cyan),Text('${(w.hourlyTemp[i] as num).round()}°',style:const TextStyle(fontWeight:FontWeight.bold))])))),
          const SizedBox(height:20),const SectionTitle('7-day forecast'),
          ...List.generate(w.dailyTime.length,(i)=>ListTile(contentPadding:EdgeInsets.zero,leading:Icon(weatherIcon(w.dailyCode[i]),color:cyan),title:Text(i==0?'Today':DateFormat('EEEE').format(DateTime.parse(w.dailyTime[i]))),subtitle:Text(condition(w.dailyCode[i])),trailing:Text('${(w.dailyMax[i] as num).round()}°  /  ${(w.dailyMin[i] as num).round()}°',style:const TextStyle(fontWeight:FontWeight.bold)))),
          const SizedBox(height:14),const SectionTitle('Nature sounds'),
          Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:Colors.white.withOpacity(.07),borderRadius:BorderRadius.circular(20)),child:Row(children:[const Icon(Icons.spa,color:cyan,size:30),const SizedBox(width:12),const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Rain ambience',style:TextStyle(fontWeight:FontWeight.bold)),Text('Relax with the sound of nature',style:TextStyle(color:Colors.white60,fontSize:12))])),IconButton(onPressed:toggleSound,icon:Icon(soundOn?Icons.stop_circle:Icons.play_circle_fill,color:cyan,size:38))])),
          if(saved.isNotEmpty)...[const SizedBox(height:20),const SectionTitle('Saved places'),...saved.map((p)=>ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.bookmark,color:cyan),title:Text(p.name),subtitle:Text(p.country),onTap:()=>changePlace(p),trailing:IconButton(onPressed:(){setState(()=>saved.remove(p));savePlaces();},icon:const Icon(Icons.close))))],
          const SizedBox(height:20),Center(child:Text('Weather data by Open-Meteo • Map data © OpenStreetMap contributors',textAlign:TextAlign.center,style:TextStyle(color:Colors.white.withOpacity(.45),fontSize:10)))
        ]
      ])),
    );
  }
}
class SectionTitle extends StatelessWidget{
 final String text;const SectionTitle(this.text,{super.key});
 @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.only(bottom:10),child:Text(text,style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)));
}
class Metric extends StatelessWidget{
 final IconData icon;final String label,value;const Metric(this.icon,this.label,this.value,{super.key});
 @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:Colors.white.withOpacity(.07),borderRadius:BorderRadius.circular(18)),child:Row(children:[Icon(icon,color:cyan),const SizedBox(width:10),Expanded(child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(color:Colors.white60,fontSize:11)),Text(value,style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold),overflow:TextOverflow.ellipsis)]))]));
}
