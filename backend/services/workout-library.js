// Reps count complete movements. Alternating exercises count both sides.
const exercises = [
  ['pushup', 'Chest', 'Push-up', 'تمرين الضغط', 'Press your body away from the floor.', 'ادفع جسمك بعيداً عن الأرض.', 'Place hands just wider than shoulders. Keep your trunk straight as you bend and extend your elbows.', 'ضع يديك أوسع قليلاً من كتفيك. حافظ على استقامة الجسم أثناء ثني المرفقين ومدهما.', 3, 8, 60, 'intermediate'],
  ['row', 'Back', 'Seated cable row', 'سحب الكابل جلوساً', 'Pull a cable handle toward your waist.', 'اسحب مقبض الكابل نحو خصرك.', 'Sit tall with feet braced. Draw elbows back beside your ribs, then return with control.', 'اجلس مستقيماً وثبّت قدميك. اسحب مرفقيك بجانب أضلاعك ثم أعد المقبض ببطء.', 3, 10, 60, 'beginner'],
  ['raise', 'Shoulders', 'Lateral raise', 'الرفع الجانبي', 'Raise two dumbbells out to the sides.', 'ارفع دمبلين إلى الجانبين.', 'Stand tall with elbows slightly bent. Lift to shoulder height and lower slowly.', 'قف مستقيماً مع ثني المرفقين قليلاً. ارفع حتى مستوى الكتفين ثم اخفض ببطء.', 2, 12, 45, 'beginner'],
  ['curl', 'Biceps', 'Dumbbell curl', 'ثني الذراع بالدمبل', 'Curl a dumbbell toward each shoulder.', 'ارفع الدمبل نحو كل كتف.', 'Keep elbows beside your torso and palms forward. Bend your elbows without swinging, then lower.', 'أبق مرفقيك بجانب جذعك وراحتيك للأمام. اثن المرفقين دون تأرجح ثم اخفض الدمبل.', 3, 10, 45, 'beginner'],
  ['pressdown', 'Triceps', 'Cable pressdown', 'دفع الكابل للأسفل', 'Extend your elbows against the cable.', 'مدّ مرفقيك لدفع الكابل.', 'Hold a high cable with elbows close to your sides. Press down, then bend your elbows to return.', 'أمسك كابلاً علوياً وأبق مرفقيك بجانبيك. ادفع للأسفل ثم اثن المرفقين للعودة.', 3, 10, 45, 'beginner'],
  ['squat', 'Legs', 'Bodyweight squat', 'قرفصاء بوزن الجسم', 'Lower and stand using your legs.', 'اخفض جسمك ثم قف باستخدام ساقيك.', 'Stand with feet about shoulder-width apart. Bend hips and knees with heels planted, then stand tall.', 'قف وقدماك بعرض الكتفين تقريباً. اثن الوركين والركبتين مع تثبيت الكعبين ثم قف.', 3, 10, 60, 'beginner'],
  ['bridge', 'Core', 'Bird dog', 'مد الذراع والساق المتعاكستين', 'Balance while extending opposite limbs.', 'حافظ على توازنك أثناء مد الأطراف المتعاكسة.', 'Begin on hands and knees. Reach one arm forward and the opposite leg back. Return and switch sides.', 'ابدأ على يديك وركبتيك. مد ذراعاً للأمام والساق المقابلة للخلف. عد وبدّل الجهة.', 2, 10, 45, 'beginner'],
  ['thruster', 'Full Body', 'Dumbbell thruster', 'قرفصاء مع دفع الدمبل', 'Combine a squat and an overhead press.', 'اجمع بين القرفصاء ودفع الدمبل فوق الرأس.', 'Start with dumbbells at your shoulders. Squat, stand and press overhead. Lower weights to your shoulders before the next rep.', 'ابدأ والدمبلان عند كتفيك. انزل للقرفصاء ثم قف وادفع فوق الرأس. أعد الدمبلين إلى كتفيك قبل التكرار التالي.', 3, 8, 90, 'advanced'],
  ['march', 'Cardio', 'Standing march', 'المشي في المكان', 'Alternate lifting each knee in place.', 'ارفع ركبتيك بالتناوب في مكانك.', 'Stand upright and lift one knee, then the other. Keep a steady rhythm. Each knee lift counts as one rep.', 'قف مستقيماً وارفع ركبة ثم الأخرى بإيقاع ثابت. كل رفعة للركبة تحسب تكراراً.', 2, 30, 30, 'beginner'],
].map(([id, group, name, nameAr, description, descriptionAr, instructions, instructionsAr, sets, reps, rest, level]) =>
  ({ id, group, name, nameAr, description, descriptionAr, instructions, instructionsAr, sets, reps, rest, level }));

const plans = {
  beginner: ['march', 'squat', 'row', 'bridge'],
  intermediate: ['squat', 'pushup', 'row', 'raise', 'curl'],
  advanced: ['thruster', 'pushup', 'row', 'pressdown', 'bridge'],
};
const planTitlesAr = { beginner: 'تمرين المبتدئين', intermediate: 'تمرين متوسط', advanced: 'تمرين متقدم' };
module.exports = { exercises, plans, planTitlesAr };
