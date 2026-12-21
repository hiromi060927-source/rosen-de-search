(function(){
function C(a,b){this.latitude=a;this.longitude=b}
function Sp(a,b){this.latitudeDelta=a;this.longitudeDelta=b}
function Rg(c,s){this.center=c;this.span=s}
function Ann(c,f,o){Object.assign(this,o||{});this.coordinate=c;this.element=typeof f==="function"?f():f}
function Map(el,o){this.el=el;this.region=(o&&o.region)||new Rg(new C(34.7,135.5),new Sp(.2,.2));this.annotations=[];this.overlays=[]}
Map.prototype={addEventListener(){},removeEventListener(){},addAnnotations(a){this.annotations.push(...a)},addAnnotation(a){this.annotations.push(a)},removeAnnotations(a){},removeAnnotation(){},
 addOverlays(){},addOverlay(){},removeOverlays(){},removeOverlay(){},setRegionAnimated(r){this.region=r},setCenterAnimated(c){},showItems(){},convertCoordinateToPointOnPage(c){return new DOMPoint(c.longitude*1000%400,c.latitude*1000%800)}};
Map.MapTypes={Standard:"standard"};Map.ColorSchemes={Light:"light",Dark:"dark"};Map.LoadPriorities={};
let seq=0;
function Search(o){this.o=o}
Search.prototype.search=function(q,cb){const c=this.o.region.center;const filt=!!this.o.pointOfInterestFilter;window.__calls=(window.__calls||0)+1;window.__q=(window.__q||[]);window.__q.push(q+(filt?"[F]":""));
  const names={"カフェ":["スターバックスコーヒー 十三店","ドトールコーヒーショップ 十三店","喫茶ルポ"],"喫茶店":["純喫茶アメリカン"],"コーヒー":["珈琲館 十三"],"古着屋":["セカンドストリート 十三店","買取大吉 十三店","古着屋 JAM"],"古着":["Vintage Sunny"],"ヴィンテージ":["ヴィンテージ ビンボ"],"セカンドストリート":["セカンドストリート 十三店"],"本屋":["紀伊國屋書店","ドコモショップ"],"書店":["ブックオフ 十三"],"焼肉":["焼肉きんぐ","叙々苑"],"ホルモン":["ホルモン道場"],"ライフフィット":["LIFE FIT 十三店","エニタイムフィットネス 十三","カーブス 十三"],"ジム":["LIFE FIT 十三店","エニタイムフィットネス 十三","カーブス 十三","FASTGYM24"],"居酒屋":["鳥貴族","大衆酒場ちとせ","居酒屋 和"],"焼き鳥":["やきとり大吉"],"酒場":["大衆酒場ちとせ"],"立ち飲み":["立ち呑み みつ"]}[q]||[q+"の店"];
  const extra=filt?[]:["ドコモショップ","ファミリーマート"];const all=[...names,...extra];const places=all.map((n,i)=>({name:n,id:"P"+(seq++),pointOfInterestCategory:i>=names.length?"Store":(q==="ジム"||q==="フィットネス"||q==="ライフフィット"?"FitnessCenter":(i%2?"Nightlife":"Restaurant")),coordinate:new C(c.latitude+.001*(i+1),c.longitude+.001),formattedAddress:"大阪"}));
  setTimeout(()=>cb(null,{places}),5)};
Search.RegionPriority={Required:"required"};
function Dir(){} Dir.prototype.eta=function(o,cb){setTimeout(()=>cb(null,{etas:o.destinations.map(()=>({expectedTravelTime:240}))}),5)};Dir.Transport={Walking:"w"};
const any=new Proxy({},{get:(t,k)=>k});
window.mapkit={init(o){},Coordinate:C,CoordinateSpan:Sp,CoordinateRegion:Rg,Map,Annotation:Ann,MarkerAnnotation:Ann,Search,Directions:Dir,
 PolylineOverlay:function(){},CircleOverlay:function(){},Style:function(o){Object.assign(this,o||{})},Padding:function(){},
 PointOfInterestCategory:any,PointOfInterestFilter:{including:l=>({l}),excludingAllCategories:{}},addEventListener(){},FeatureVisibility:any};
if(window.__rosenMK)window.__rosenMK();
})();
