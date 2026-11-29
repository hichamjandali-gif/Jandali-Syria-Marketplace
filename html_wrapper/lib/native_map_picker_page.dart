import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:webview_flutter/webview_flutter.dart';

const Color _mapGreen=Color(0xFF16834A);
const double _defaultLat=33.5138,_defaultLon=36.2765;
const String _mapBaseUrl='https://hichamjandali-gif.github.io/Jandali-Syria-Marketplace/';

class NativeMapSelection {
 const NativeMapSelection({required this.latitude,required this.longitude,required this.radiusKm,required this.city,required this.country,required this.postalCode,required this.district});
 final double latitude,longitude; final int radiusKm;
 final String city,country,postalCode,district;
 String get label=>[if(postalCode.isNotEmpty)postalCode,if(city.isNotEmpty)city,if(country.isNotEmpty)country].join(' ');
}

class NativeMapPickerPage extends StatefulWidget {
 const NativeMapPickerPage({super.key,required this.initialLatitude,required this.initialLongitude,required this.initialRadiusKm});
 final double initialLatitude,initialLongitude; final int initialRadiusKm;
 @override State<NativeMapPickerPage> createState()=>_NativeMapPickerPageState();
}
class _NativeMapPickerPageState extends State<NativeMapPickerPage>{
 late double _lat,_lon; late int _radius;
 final _search=TextEditingController(); WebViewController? _web;
 bool _busy=false,_ready=false;
 String _city='',_country='',_postcode='',_district='',_status='ابحث عن مدينة أو رمز بريدي لعرض الخريطة';
 bool get _validInitial=>widget.initialLatitude.isFinite&&widget.initialLongitude.isFinite&&widget.initialLatitude.abs()<=90&&widget.initialLongitude.abs()<=180&&(widget.initialLatitude!=0||widget.initialLongitude!=0);
 @override void initState(){super.initState();_lat=_validInitial?widget.initialLatitude:_defaultLat;_lon=_validInitial?widget.initialLongitude:_defaultLon;_radius=widget.initialRadiusKm.clamp(2,500).toInt();unawaited(_createMap());}

 Future<void> _createMap() async{
  try{
   // Load Leaflet from the APK and execute it in this WebView itself.
   // No MapLibre, iframe injection, CDN, or remote JavaScript dependency.
   final js=await rootBundle.loadString('assets/vendor/leaflet.js');
   final css=await rootBundle.loadString('assets/vendor/leaflet.css');
   final html=_mapHtml(js,css);
   final c=WebViewController();
   await c.setJavaScriptMode(JavaScriptMode.unrestricted);
   await c.setBackgroundColor(const Color(0xFFE8EAED));
   await c.setNavigationDelegate(NavigationDelegate(
    onPageFinished:(_){if(mounted)setState(()=>_ready=true);},
    onWebResourceError:(e){if(e.isForMainFrame==true&&mounted)setState(()=>_status='تعذر تحميل صفحة الخريطة: '+e.description);}
   ));
   if(mounted)setState(()=>_web=c);
   await c.loadHtmlString(html,baseUrl:_mapBaseUrl);
  }catch(e){if(mounted)setState(()=>_status='تعذر تجهيز الخريطة المرفقة: '+e.toString());}
 }

 String _mapHtml(String js,String css){
  final lat=_lat.toStringAsFixed(7),lon=_lon.toStringAsFixed(7),radius=_radius.toString();
  return '''
<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
<style>html,body,#map{width:100%;height:100%;margin:0;padding:0;background:#e8eaed}body{overflow:hidden}
$css
.jandali-pin{width:26px;height:26px;position:relative;background:#e53935;border:3px solid #fff;border-radius:50% 50% 50% 0;transform:rotate(-45deg);box-shadow:0 2px 7px #0006}
.jandali-pin:after{content:"";position:absolute;width:8px;height:8px;left:6px;top:6px;border-radius:50%;background:#fff}
.leaflet-control-attribution{font-size:10px!important}</style></head><body><div id="map"></div>
<script>$js</script><script>
(function(){
 const center=[$lat,$lon],map=L.map('map',{zoomControl:true,scrollWheelZoom:true}).setView(center,12);
 L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png',{maxZoom:19,attribution:'© <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>'}).addTo(map);
 const icon=L.divIcon({className:'',html:'<div class="jandali-pin"></div>',iconSize:[32,38],iconAnchor:[16,34]});
 const marker=L.marker(center,{icon:icon,title:'مركز البحث'}).addTo(map);
 const circle=L.circle(center,{radius:$radius*1000,color:'#1677ff',weight:3,fillColor:'#1677ff',fillOpacity:0.14}).addTo(map);
 function fit(){map.fitBounds(circle.getBounds(),{padding:[20,20],maxZoom:13});}
 window.jandaliMapSetLocation=function(lat,lon){const p=[Number(lat),Number(lon)];if(!Number.isFinite(p[0])||!Number.isFinite(p[1])||Math.abs(p[0])>90||Math.abs(p[1])>180)return;marker.setLatLng(p);circle.setLatLng(p);map.setView(p,12);fit();};
 window.jandaliMapUpdateRadius=function(km){const n=Math.max(2,Math.min(500,Number(km)||2));circle.setRadius(n*1000);fit();};
 fit();setTimeout(()=>{map.invalidateSize(true);fit();},250);window.addEventListener('resize',()=>map.invalidateSize(true));
})();
</script></body></html>''';
 }

 Future<void> _searchCity() async{
  final q=_search.text.trim();if(q.isEmpty||_busy)return;
  setState(()=>_busy=true);setState(()=>_status='جارٍ البحث عن '+q+'…');
  final client=HttpClient()..connectionTimeout=const Duration(seconds:15);
  try{
   final uri=Uri.https('nominatim.openstreetmap.org','/search',{'q':q,'format':'jsonv2','addressdetails':'1','limit':'1'});
   final req=await client.getUrl(uri);
   req.headers.set(HttpHeaders.userAgentHeader,'JandaliArabMarket/1.0 (https://github.com/hichamjandali-gif/Jandali-Syria-Marketplace)');
   req.headers.set(HttpHeaders.acceptLanguageHeader,'ar,en');
   final res=await req.close(),body=await utf8.decoder.bind(res).join();
   if(res.statusCode!=HttpStatus.ok)throw Exception('تعذر البحث عن المدينة ('+res.statusCode.toString()+')');
   final results=jsonDecode(body) as List<dynamic>;
   if(results.isEmpty)throw Exception('لم يتم العثور على المدينة. اكتب المدينة والبلد');
   final item=results.first as Map<String,dynamic>,a=(item['address'] as Map<String,dynamic>?)??{};
   final lat=double.tryParse(item['lat'].toString()),lon=double.tryParse(item['lon'].toString());
   if(lat==null||lon==null||!lat.isFinite||!lon.isFinite)throw Exception('الإحداثيات غير صحيحة');
   _lat=lat;_lon=lon;_postcode=(a['postcode']??'').toString();
   _city=(a['city']??a['town']??a['village']??a['municipality']??a['county']??'').toString();
   _country=(a['country']??'').toString();_district=(a['suburb']??a['neighbourhood']??'').toString();
   if(_ready&&_web!=null)await _web!.runJavaScript('window.jandaliMapSetLocation('+lat.toStringAsFixed(7)+','+lon.toStringAsFixed(7)+');window.jandaliMapUpdateRadius('+_radius.toString()+');');
   if(mounted)setState(()=>_status=[_postcode,_city,_country].where((s)=>s.isNotEmpty).join('، '));
  }catch(e){if(mounted)setState(()=>_status=e.toString().replaceFirst('Exception: ',''));}
  finally{client.close(force:true);if(mounted)setState(()=>_busy=false);}
 }

 Future<void> _useGps() async{
  if(_busy)return;
  setState(()=>_busy=true);
  try{
   if(!await Geolocator.isLocationServiceEnabled())throw Exception('خدمة الموقع مغلقة. فعّل GPS أو استخدم البحث اليدوي');
   var permission=await Geolocator.checkPermission();
   if(permission==LocationPermission.denied)permission=await Geolocator.requestPermission();
   if(permission==LocationPermission.denied||permission==LocationPermission.deniedForever)throw Exception('إذن الموقع غير متاح؛ يمكنك البحث بالمدينة بدلاً منه');
   final pos=await Geolocator.getCurrentPosition(locationSettings:const LocationSettings(accuracy:LocationAccuracy.high,timeLimit:Duration(seconds:20)));
   _lat=pos.latitude;_lon=pos.longitude;

   // Reverse geocoding is best-effort: GPS positioning still succeeds if the
   // geocoder is temporarily unavailable or has no postal-code result.
   try{
    final client=HttpClient()..connectionTimeout=const Duration(seconds:10);
    try{
     final uri=Uri.https('nominatim.openstreetmap.org','/reverse',{
      'lat':_lat.toStringAsFixed(7),'lon':_lon.toStringAsFixed(7),
      'format':'jsonv2','addressdetails':'1','zoom':'18'
     });
     final request=await client.getUrl(uri);
     request.headers.set(HttpHeaders.userAgentHeader,'JandaliArabMarket/1.0 (https://github.com/hichamjandali-gif/Jandali-Syria-Marketplace)');
     request.headers.set(HttpHeaders.acceptLanguageHeader,'ar,en,de');
     final response=await request.close();
     if(response.statusCode==HttpStatus.ok){
      final data=jsonDecode(await utf8.decoder.bind(response).join()) as Map<String,dynamic>;
      final address=(data['address'] as Map<String,dynamic>?)??{};
      _postcode=(address['postcode']??'').toString();
      _city=(address['city']??address['town']??address['village']??address['municipality']??address['county']??'').toString();
      _country=(address['country']??'').toString();
      _district=(address['suburb']??address['neighbourhood']??'').toString();
      final label=[_postcode,_city,_country].where((s)=>s.isNotEmpty).join(' ');
      if(label.isNotEmpty)_search.text=label;
     }
    }finally{client.close(force:true);}
   }catch(_){}

   if(_ready&&_web!=null){
    await _web!.runJavaScript('window.jandaliMapSetLocation('+_lat.toString()+','+_lon.toString()+');window.jandaliMapUpdateRadius('+_radius.toString()+');');
   }
   if(mounted){
    final label=[_postcode,_city,_country].where((s)=>s.isNotEmpty).join('، ');
    setState(()=>_status=label.isEmpty?'تم تحديد موقع GPS':'تم تحديد موقع GPS • '+label);
   }
  }catch(e){if(mounted)setState(()=>_status=e.toString().replaceFirst('Exception: ',''));}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _updateRadius()async{if(_ready&&_web!=null)await _web!.runJavaScript('window.jandaliMapUpdateRadius('+_radius.toString()+');');}
 void _confirm()=>Navigator.of(context).pop(NativeMapSelection(latitude:_lat,longitude:_lon,radiusKm:_radius,city:_city,country:_country,postalCode:_postcode,district:_district));
 @override void dispose(){_search.dispose();super.dispose();}

 @override Widget build(BuildContext context){
  final c=_web;
  return Scaffold(appBar:AppBar(automaticallyImplyLeading:false,leading:IconButton(tooltip:'تأكيد المكان',onPressed:_confirm,icon:const Icon(Icons.check)),title:const Text('اختر موقع البحث'),backgroundColor:_mapGreen,foregroundColor:Colors.white),
   body:Column(children:[
    Padding(padding:const EdgeInsets.fromLTRB(12,8,12,2),child:TextField(controller:_search,textInputAction:TextInputAction.search,onSubmitted:(_)=>_searchCity(),decoration:InputDecoration(hintText:'ابحث عن مدينة أو رمز بريدي',prefixIcon:const Icon(Icons.search),suffixIcon:IconButton(tooltip:'بحث',onPressed:_busy?null:_searchCity,icon:const Icon(Icons.arrow_forward)),border:const OutlineInputBorder(),isDense:true))),
    Padding(padding:const EdgeInsets.fromLTRB(12,8,12,4),child:SizedBox(width:double.infinity,height:52,child:ElevatedButton.icon(
      onPressed:_busy?null:_useGps,
      icon:_busy?const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):const Icon(Icons.my_location,size:22),
      label:const Text('📍 استخدم موقعي الحالي',style:TextStyle(fontSize:15,fontWeight:FontWeight.w800)),
      style:ElevatedButton.styleFrom(backgroundColor:_mapGreen,foregroundColor:Colors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12))),
    ))),
    Padding(padding:const EdgeInsets.fromLTRB(16,5,16,0),child:Row(children:[const Text('Umkreis'),const Spacer(),Text('$_radius km')])),
    Slider(value:_radius.toDouble(),min:2,max:500,divisions:498,activeColor:_mapGreen,onChanged:(v){setState(()=>_radius=v.round());unawaited(_updateRadius());}),
    Expanded(child:c==null||!_ready?const Center(child:CircularProgressIndicator()):WebViewWidget(controller:c)),
    Padding(padding:const EdgeInsets.fromLTRB(12,6,12,10),child:Row(children:[Expanded(child:Text(_status,maxLines:2,overflow:TextOverflow.ellipsis)),IconButton.filledTonal(tooltip:'موقعي GPS (اختياري)',onPressed:_busy?null:_useGps,icon:const Icon(Icons.my_location))]))
   ]));
 }
}

class NativeMapPreviewPage extends StatefulWidget{
 const NativeMapPreviewPage({super.key,required this.latitude,required this.longitude});
 final double latitude,longitude;
 @override State<NativeMapPreviewPage> createState()=>_NativeMapPreviewPageState();
}
class _NativeMapPreviewPageState extends State<NativeMapPreviewPage>{
 WebViewController? _web;bool _ready=false;
 @override void initState(){super.initState();unawaited(_load());}
 Future<void> _load()async{
  try{
   final js=await rootBundle.loadString('assets/vendor/leaflet.js'),css=await rootBundle.loadString('assets/vendor/leaflet.css');
   final lat=widget.latitude.toStringAsFixed(7),lon=widget.longitude.toStringAsFixed(7);
   final html='''<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><style>html,body,#map{height:100%;margin:0}$css .pin{width:26px;height:26px;background:#e53935;border:3px solid white;border-radius:50% 50% 50% 0;transform:rotate(-45deg)}</style></head><body><div id="map"></div><script>$js</script><script>const m=L.map('map').setView([$lat,$lon],13);L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png',{maxZoom:19,attribution:'© OpenStreetMap'}).addTo(m);const i=L.divIcon({className:'',html:'<div class="pin"></div>',iconSize:[32,38],iconAnchor:[16,34]});L.marker([$lat,$lon],{icon:i}).addTo(m);setTimeout(()=>m.invalidateSize(true),250);</script></body></html>''';
   final c=WebViewController();await c.setJavaScriptMode(JavaScriptMode.unrestricted);await c.setBackgroundColor(const Color(0xFFE8EAED));await c.setNavigationDelegate(NavigationDelegate(onPageFinished:(_){if(mounted)setState(()=>_ready=true);}));
   if(mounted)setState(()=>_web=c);await c.loadHtmlString(html,baseUrl:_mapBaseUrl);
  }catch(_){}
 }
 @override Widget build(BuildContext context){final c=_web;return Scaffold(appBar:AppBar(title:const Text('موقع الإعلان'),backgroundColor:_mapGreen,foregroundColor:Colors.white),body:c==null||!_ready?const Center(child:CircularProgressIndicator()):WebViewWidget(controller:c));}
}
