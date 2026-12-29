
class Question {
  const Question(
      {required this.id,
      required this.category,
      required this.text,
      required this.options,
      required this.answer,
      required this.explanation,
      required this.difficulty});
  final String id, category, text, explanation, difficulty;
  final List<String> options;
  final int answer;
  factory Question.fromJson(Map<String, dynamic> j) => Question(
      id: j['id'] as String,
      category: j['category'] as String,
      text: j['question'] as String,
      options: List<String>.from(j['options'] as List),
      answer: j['correctAnswer'] as int,
      explanation: j['explanation'] as String,
      difficulty: j['difficulty'] as String);
}

