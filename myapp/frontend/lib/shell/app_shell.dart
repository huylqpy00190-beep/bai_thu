import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/menu.dart';

class AppShell extends StatelessWidget {
  final Widget child;
  const AppShell({super.key, required this.child});

  void _navigate(BuildContext context, String path, bool compact) {
    if (compact) Scaffold.of(context).closeDrawer();
    context.go(path);
  }

  Widget _navigation(BuildContext context,String loc,{bool compact=false})=>Container(
    width:compact?null:258,color:Colors.white,
    child:ListView(padding:EdgeInsets.zero,children:[
      const Padding(padding:EdgeInsets.fromLTRB(20,22,16,18),child:Row(children:[Icon(Icons.restaurant_menu,color:Colors.indigo),SizedBox(width:10),Text('Restaurant POS',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold,color:Colors.indigo))])),
      ListTile(leading:const Icon(Icons.dashboard_outlined),title:const Text('Tổng quan'),selected:loc=='/',onTap:()=>_navigate(context,'/',compact)),
      for(final g in menu) ExpansionTile(leading:Icon(g.icon),title:Text(g.title),initiallyExpanded:g.items.any((i)=>i.path==loc),children:[
        for(final i in g.items) ListTile(contentPadding:const EdgeInsets.only(left:40,right:16),leading:Icon(i.icon,size:20),title:Text(i.title,style:const TextStyle(fontSize:14)),selected:loc==i.path,onTap:()=>_navigate(context,i.path,compact)),
      ]),
    ]),
  );

  Widget _topbar(BuildContext context)=>Container(height:60,color:Colors.white,padding:const EdgeInsets.symmetric(horizontal:20),child:Row(mainAxisAlignment:MainAxisAlignment.end,children:[
    FutureBuilder<SharedPreferences>(future:SharedPreferences.getInstance(),builder:(_,s)=>Text('Xin chào, ${s.data?.getString('name')??''} (${s.data?.getString('role')??''})')),
    const SizedBox(width:8),
    IconButton(tooltip:'Đăng xuất',icon:const Icon(Icons.logout),onPressed:()async{final prefs=await SharedPreferences.getInstance();await prefs.clear();if(context.mounted)context.go('/login');}),
  ]));

  @override Widget build(BuildContext context){
    final loc=GoRouterState.of(context).uri.path;
    return LayoutBuilder(builder:(context,c){
      if(c.maxWidth<850)return Scaffold(
        drawer:Drawer(child:Builder(builder:(drawerContext)=>_navigation(drawerContext,loc,compact:true))),
        appBar:AppBar(title:const Text('Restaurant POS'),actions:[FutureBuilder<SharedPreferences>(future:SharedPreferences.getInstance(),builder:(_,s)=>Padding(padding:const EdgeInsets.symmetric(horizontal:8),child:Center(child:Text(s.data?.getString('name')??'')))),IconButton(icon:const Icon(Icons.logout),onPressed:()async{final prefs=await SharedPreferences.getInstance();await prefs.clear();if(context.mounted)context.go('/login');})]),
        body:child,
      );
      return Scaffold(body:Row(children:[_navigation(context,loc),const VerticalDivider(width:1),Expanded(child:Column(children:[_topbar(context),const Divider(height:1),Expanded(child:child)]))]));
    });
  }
}
