'use strict';
const manifest = require('../../data/training/trainer-eligibility.v1.json');
const associations = new Map(manifest.associations.filter(a=>a.status==='supported').map(a=>[a.exerciseId,a]));
const categories = ['chest','back','shoulders','biceps','triceps','traps','forearms','legs','calves','abs'];
function allowedEquipment(id) {
  return [...new Set((associations.get(id)?.sourceAssociations || []).filter(s=>s.equipmentReadingStatus==='clear').flatMap(s=>s.equipmentIds))];
}
function decorate(record, equipment = new Map()) {
  const source = associations.get(record.id);
  const valid = allowedEquipment(record.id).filter(id=>equipment.get(id)?.status==='verified' && equipment.get(id)?.exerciseIds?.includes(record.id));
  return {...record,
    name: source ? {...record.name, ar:source.sourceLabel} : record.name,
    trainerEligible:!!source && record.active===true,
    gymCategory:source?.category ?? null,
    sourceAssociations:source?.sourceAssociations || [],
    equipmentOptions:valid,
    observedEquipmentIds:allowedEquipment(record.id),
  };
}
module.exports = {associations,categories,allowedEquipment,decorate};
