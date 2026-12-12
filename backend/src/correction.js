const COMPONENTS = ['teacher', 'part_a', 'part_b', 'both', 'all'];

function correctionStatusColumns(component) {
  if (!COMPONENTS.includes(component)) return null;
  const columns = [];
  if (component === 'teacher' || component === 'both' || component === 'all') columns.push('teacher_status');
  if (component === 'part_a' || component === 'both' || component === 'all') columns.push('part_a_status');
  if (component === 'part_b' || component === 'both' || component === 'all') columns.push('part_b_status');
  return columns;
}

module.exports = { correctionStatusColumns };
