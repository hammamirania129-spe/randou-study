import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lilo_study/main.dart';

void main() {
  testWidgets('Test de la page de connexion Lolli Study',
      (WidgetTester tester) async {
    // Simuler un utilisateur non connecté
    SharedPreferences.setMockInitialValues({});

    // Lancer notre application
    await tester.pumpWidget(const LiloApp());
    await tester.pumpAndSettle();

    // Vérifier la page de connexion
    expect(find.text('Lolli Study'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Mot de passe'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text('Créer un compte'), findsOneWidget);

    // Vérifier la navigation vers l'inscription
    await tester.tap(find.text('Créer un compte'));
    await tester.pumpAndSettle();

    expect(find.text('Nom et prénom'), findsOneWidget);
    expect(find.text("S'inscrire"), findsOneWidget);
  });
}