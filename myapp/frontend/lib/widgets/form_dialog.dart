import 'package:flutter/material.dart';

Future<Map<String,String>?> showDataForm(BuildContext context,{required String title,required Map<String,String> fields,Map<String,String> initial=const {}})async{
  final controllers={for(final entry in fields.entries)entry.key:TextEditingController(text:initial[entry.key]??'')};
  final result=await showDialog<Map<String,String>>(context:context,builder:(context)=>AlertDialog(
    title:Text(title),content:SizedBox(width:440,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      for(final entry in fields.entries)Padding(padding:const EdgeInsets.only(bottom:12),child:TextField(controller:controllers[entry.key],decoration:InputDecoration(labelText:entry.value,border:const OutlineInputBorder()))),
    ]))),
    actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Hủy')),FilledButton(onPressed:()=>Navigator.pop(context,{for(final e in controllers.entries)e.key:e.value.text.trim()}),child:const Text('Lưu'))],
  ));
  for(final controller in controllers.values){controller.dispose();}
  return result;
}
