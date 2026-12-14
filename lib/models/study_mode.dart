enum StudyMode {
  explain('Explain', 'Explain clearly in simple, step-by-step language.'),
  quiz(
    'Quiz',
    'Teach by asking one question at a time; wait for the student to answer.',
  ),
  summarize(
    'Summarize',
    'Give a concise, well-organized summary with key takeaways.',
  );

  const StudyMode(this.label, this.instruction);

  final String label;
  final String instruction;
}
