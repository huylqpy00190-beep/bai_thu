import 'package:flutter/material.dart';
import '../core/api.dart';
import '../widgets/confirm_dialog.dart';

class BackupPage extends StatefulWidget {const BackupPage({super.key});@override State<BackupPage> createState()=>_BackupPageState();}
class _BackupPageState extends State<BackupPage>{
 List backups=[];bool loading=true,busy=false;
 @override void initState(){super.initState();load();}
 Future<void> load()async{try{backups=await Api.get('/backups') as List;}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}if(mounted)setState(()=>loading=false);}
 Future<void> create()async{setState(()=>busy=true);try{await Api.post('/backups',{});await load();if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Đã tạo bản sao lưu')));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}if(mounted)setState(()=>busy=false);}
 Future<void> restore(String name)async{if(!await confirmAction(context,title:'Khôi phục dữ liệu?',message:'Dữ liệu hiện tại sẽ được thay bằng bản sao lưu $name.'))return;setState(()=>busy=true);try{await Api.post('/backups/restore',{'file':name});if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Đã khôi phục dữ liệu')));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}if(mounted)setState(()=>busy=false);}
 @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(24),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Sao lưu và khôi phục',style:Theme.of(context).textTheme.headlineSmall),const SizedBox(height:8),const Text('Các bản sao lưu được lưu trong thư mục backups đã mount trên máy chủ Docker.'),const SizedBox(height:16),Row(children:[FilledButton.icon(onPressed:busy?null:create,icon:const Icon(Icons.backup),label:Text(busy?'Đang xử lý':'Tạo bản sao lưu')),IconButton(onPressed:load,icon:const Icon(Icons.refresh))]),const SizedBox(height:12),Expanded(child:loading?const Center(child:CircularProgressIndicator()):backups.isEmpty?const Center(child:Text('Chưa có bản sao lưu')):Card(child:ListView.separated(itemCount:backups.length,separatorBuilder:(_,__)=>const Divider(height:1),itemBuilder:(context,i){final b=backups[i];return ListTile(leading:const Icon(Icons.description_outlined),title:Text('${b['file']}'),subtitle:Text('${b['size']} • ${b['created_at']}'),trailing:FilledButton.tonal(onPressed:busy?null:()=>restore(b['file']),child:const Text('Khôi phục')));}))) ]));
}
