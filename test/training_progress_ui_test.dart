import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_land/features/progress/training_progress_page.dart';
import 'package:fitness_land/features/authentication/application/auth_providers.dart';
import 'package:fitness_land/features/authentication/data/member_auth_api.dart';
import 'package:fitness_land/features/authentication/domain/auth_user.dart';
import 'package:fitness_land/services/firebase/firebase_providers.dart';
import 'package:fitness_land/l10n/app_localizations.dart';
class ProgressFake extends Fake implements MemberAuthApi {
 int summaries=0;
 @override Future<Map<String,dynamic>> trainingProgress(String uid,String path,{Map<String,dynamic>? body})async{
 if(path=='summary'){summaries++;return {'today':'2026-12-02','finished':0,'personalRecordCount':0,'records':[],'recordsCursor':null,'program':null,'calendar':{'weekly':[{'date':'2026-12-02','state':'rest'}],'consistency':null,'streak':0}};}
 return {'items':[],'cursor':null};
 }
}
void main(){for(final locale in ['en','ar']){testWidgets('progress empty state uses real zero counts and no fabricated points $locale',(tester)async{
 tester.view.physicalSize=const Size(320,740);tester.view.devicePixelRatio=1;addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
 final api=ProgressFake();await tester.pumpWidget(ProviderScope(overrides:[authStateProvider.overrideWith((ref)=>Stream.value(const AuthUser(uid:'m'))),memberAuthApiProvider.overrideWithValue(api)],child:MaterialApp(locale:Locale(locale),localizationsDelegates:AppLocalizations.localizationsDelegates,supportedLocales:AppLocalizations.supportedLocales,theme:locale=='ar'?ThemeData.dark():ThemeData.light(),home:const MemberTrainingProgress(uid:'m'))));await tester.pumpAndSettle();
 expect(find.text('0'),findsWidgets);expect(api.summaries,1);expect(tester.takeException(),isNull);
 await tester.drag(find.byType(ListView).first,const Offset(0,-450));await tester.pumpAndSettle();expect(api.summaries,1);
 await tester.pumpWidget(const SizedBox());
 });}}
