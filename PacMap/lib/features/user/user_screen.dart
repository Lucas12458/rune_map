


import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

class UserScreen  extends StatefulWidget{
  @Preview(
    name: "User Info Preview",
  )
  const UserScreen({super.key});

  @override
  State<StatefulWidget> createState() => _UserScreenState();




}


class _UserScreenState extends State<UserScreen>{


  @override
  Widget build(BuildContext context) {
    return Scaffold(body: Text("Test"),);
  }

}