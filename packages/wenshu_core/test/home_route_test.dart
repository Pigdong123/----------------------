import 'package:flutter_test/flutter_test.dart';

import 'package:wenshu_core/core/state/home_route.dart';

void main() {
  test('home entry is hidden only on the home tab', () {
    expect(homeEntryVisible(0), isFalse);
    expect(homeEntryVisible(1), isTrue);
    expect(homeEntryVisible(2), isTrue);
    expect(homeEntryVisible(3), isTrue);
    expect(homeEntryVisible(4), isTrue);
  });

  test('hash fragment maps to HomeShell tabs', () {
    expect(homeTabFromFragment(''), 0);
    expect(homeTabFromFragment('/'), 0);
    expect(homeTabFromFragment('/home'), 0);
    expect(homeTabFromFragment('/tasks'), 1);
    expect(homeTabFromFragment('tasks'), 1);
    expect(homeTabFromFragment('#/tasks'), 1);
    expect(homeTabFromFragment('/#/tasks'), 1);
    expect(homeTabFromFragment('/#/tasks?x=1'), 1);
    expect(homeTabFromFragment('/?tab=tasks'), 1);
    expect(homeTabFromFragment('?tab=files'), 2);
    expect(homeTabFromFragment('/?tab=offline'), 3);
    expect(homeTabFromFragment('/?tab=profile'), 4);
    expect(homeTabFromFragment('/files'), 2);
    expect(homeTabFromFragment('/offline'), 3);
    expect(homeTabFromFragment('/profile'), 4);
    expect(homeTabFromFragment('/unknown'), 0);
  });
}
