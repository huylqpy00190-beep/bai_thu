import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/format.dart';
import '../widgets/date_range_bar.dart';
import '../widgets/kpi_card.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override State<DashboardPage> createState() => _DashboardPageState();
}
class _DashboardPageState extends State<DashboardPage> {
  DateTimeRange range=DateTimeRange(start:DateTime.now().subtract(const Duration(days:6)),end:DateTime.now());
  Map<String,dynamic>? data;String? error;bool loading=true;
  @override void initState(){super.initState();load();}
  String iso(DateTime d)=>'${d.year.toString().padLeft(4,'0')}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
  Future<void> load()async{
    setState(()=>loading=true);
    try{data=await Api.get('/dashboard/summary?from=${iso(range.start)}&to=${iso(range.end)}') as Map<String,dynamic>;error=null;}
    catch(e){error='$e';}
    if(mounted)setState(()=>loading=false);
  }
  @override Widget build(BuildContext context){
    final d=data;
    final daily=(d?['daily'] as List? ?? const []);
    final top=(d?['top'] as List? ?? const []);
    final spots=[for(var i=0;i<daily.length;i++)FlSpot(i.toDouble(),double.tryParse('${daily[i]['revenue']}')??0)];
    return LayoutBuilder(builder:(context,box){
      final narrow=box.maxWidth<900;
      return SingleChildScrollView(padding:EdgeInsets.all(narrow?16:28),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Tổng quan kinh doanh',style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.bold)),const SizedBox(height:4),Text('Theo dõi tình hình bán hàng của cửa hàng',style:Theme.of(context).textTheme.bodyMedium)])),DateRangeBar(range:range,onChanged:(v){range=v;load();})]),
        const SizedBox(height:20),
        if(error!=null)Card(child:ListTile(leading:const Icon(Icons.error_outline,color:Colors.red),title:Text(error!),trailing:IconButton(onPressed:load,icon:const Icon(Icons.refresh)))),
        if(loading)const LinearProgressIndicator(),
        if(d!=null) ...[
          Wrap(spacing:12,runSpacing:12,children:[
            SizedBox(width:narrow?(box.maxWidth-12)/2:(box.maxWidth-36)/4,child:KpiCard(title:'Doanh thu',value:formatMoney(d['revenue']),icon:Icons.payments_outlined,color:Colors.teal,caption:'Trong khoảng đã chọn')),
            SizedBox(width:narrow?(box.maxWidth-12)/2:(box.maxWidth-36)/4,child:KpiCard(title:'Đơn hoàn tất',value:'${d['orders']}',icon:Icons.receipt_long_outlined,color:Colors.indigo,caption:'Trong khoảng đã chọn')),
            SizedBox(width:narrow?(box.maxWidth-12)/2:(box.maxWidth-36)/4,child:KpiCard(title:'Giá trị đơn TB',value:formatMoney(d['average_order']),icon:Icons.trending_up,color:Colors.orange)),
            SizedBox(width:narrow?(box.maxWidth-12)/2:(box.maxWidth-36)/4,child:KpiCard(title:'Khách hàng',value:'${d['customers']}',icon:Icons.people_outline,color:Colors.purple,caption:'Tổng khách hàng')),
          ]),
          const SizedBox(height:16),
          if(narrow) ...[
            _chart(spots,daily,box.maxWidth),const SizedBox(height:16),_topItems(top),
          ] else Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(flex:3,child:_chart(spots,daily,box.maxWidth*0.62)),const SizedBox(width:16),Expanded(flex:2,child:_topItems(top))]),
        ],
      ]));
    });
  }
  Widget _chart(List<FlSpot> spots,List daily,double width)=>SizedBox(height:350,child:Card(child:Padding(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('Doanh thu theo ngày',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold)),const SizedBox(height:20),
    Expanded(child:spots.isEmpty?const Center(child:Text('Chưa có dữ liệu trong khoảng này')):LineChart(LineChartData(
      gridData:const FlGridData(show:true,drawVerticalLine:false),
      titlesData:FlTitlesData(topTitles:const AxisTitles(),rightTitles:const AxisTitles(),leftTitles:const AxisTitles(),bottomTitles:AxisTitles(sideTitles:SideTitles(showTitles:true,interval:daily.length>7?2:1,getTitlesWidget:(v,m){final i=v.toInt();if(i<0||i>=daily.length)return const SizedBox.shrink();final day='${daily[i]['day']}';return Padding(padding:const EdgeInsets.only(top:8),child:Text(day.length>=10?day.substring(8,10):day,style:const TextStyle(fontSize:10)));}))),
      borderData:FlBorderData(show:false),lineBarsData:[LineChartBarData(spots:spots,isCurved:true,color:Theme.of(context).colorScheme.primary,barWidth:3,dotData:const FlDotData(show:false),belowBarData:BarAreaData(show:true,color:Theme.of(context).colorScheme.primary.withValues(alpha:.1)))]))),
  ]))));
  Widget _topItems(List items)=>SizedBox(height:350,child:Card(child:Padding(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('Món bán chạy',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold)),const SizedBox(height:12),
    if(items.isEmpty)const Expanded(child:Center(child:Text('Chưa có dữ liệu')))
    else Expanded(child:ListView.separated(itemCount:items.length,separatorBuilder:(_,__)=>const Divider(height:1),itemBuilder:(context,i){final item=items[i];return ListTile(contentPadding:EdgeInsets.zero,leading:CircleAvatar(child:Text('${i+1}')),title:Text('${item['name']}',maxLines:1,overflow:TextOverflow.ellipsis),trailing:Text('${item['qty']} phần',style:const TextStyle(fontWeight:FontWeight.w600)));}))
  ]))));
}
