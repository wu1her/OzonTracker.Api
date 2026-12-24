import test from 'node:test';
import assert from 'node:assert/strict';
import {latestChartDay,periodBuckets,metricValue,precedingPeriod,valueSummary,addDays} from '../ClientApp/src/chartData.ts';
const point=(id,day,price=100,soldUnits=10,stocks=5)=>({id,capturedAt:`${day}T12:00:00Z`,price,ozonCardPrice:price*.94,stocks,soldUnits,rating:4.5,reviewCount:20});
test('daily grouping uses the last observed snapshot and leaves missing days null',()=>{
 const rows=periodBuckets([point(1,'2026-10-20',100),point(3,'2026-10-20',80),point(2,'2026-10-20',90),point(4,'2026-10-22',70)],'2026-10-20','2026-10-22',false);
 assert.deepEqual(rows.map(b=>metricValue(b,'price')),[80,null,70]);
});
test('weekly stock is the closing balance, not a sum of daily balances',()=>{
 const rows=periodBuckets([point(1,'2026-10-19',100,10,40),point(2,'2026-10-20',100,13,37),point(3,'2026-10-25',100,20,30)],'2026-10-19','2026-10-25',true);
 assert.equal(rows.length,1);assert.equal(metricValue(rows[0],'stocks'),30);
});
test('sales use differences of cumulative counters, not cumulative totals',()=>{
 const rows=periodBuckets([point(1,'2026-10-18',100,100),point(2,'2026-10-19',100,103),point(3,'2026-10-25',100,125)],'2026-10-19','2026-10-25',true);
 assert.equal(metricValue(rows[0],'sales'),25);
});
test('sales without an opening baseline or after a reset are unknown',()=>{
 assert.equal(metricValue(periodBuckets([point(1,'2026-10-20',100,100)],'2026-10-20','2026-10-20',false)[0],'sales'),null);
 const rows=periodBuckets([point(1,'2026-10-19',100,100),point(2,'2026-10-20',100,10)],'2026-10-20','2026-10-20',false);
 assert.equal(metricValue(rows[0],'sales'),null);
});
test('zero stock remains zero; missing data is not converted to zero',()=>{
 const rows=periodBuckets([point(1,'2026-10-20',100,10,0)],'2026-10-20','2026-10-21',false);
 assert.equal(metricValue(rows[0],'stocks'),0);assert.equal(metricValue(rows[1],'stocks'),null);
});
test('comparison selects a preceding window of equal length across year and leap day',()=>{
 assert.deepEqual(precedingPeriod('2026-01-01','2026-01-07'),{from:'2025-12-25',to:'2025-12-31'});
 assert.equal(addDays('2024-03-01',-1),'2024-02-29');
});
test('invalid or excessive custom ranges do not throw or allocate a huge chart',()=>{
 assert.deepEqual(periodBuckets([],'','2026-10-23',false),[]);
 assert.deepEqual(periodBuckets([],'2026-10-23','2026-10-01',false),[]);
 assert.deepEqual(periodBuckets([],'2020-01-01','2026-10-23',false),[]);
 assert.doesNotThrow(()=>precedingPeriod('','2026-10-23'));
});
test('summary excludes gaps and does not invent a percentage from zero or one sample',()=>{
 assert.deepEqual(valueSummary([100,null,80]),{min:80,max:100,change:-20});
 assert.equal(valueSummary([0,30]).change,null);assert.equal(valueSummary([50]).change,null);
});

test('partial weeks retain the baseline across gaps and exclude later observations', () => {
  const history = [
    point(5, '2026-10-17', 100, 99),
    point(4, '2026-10-16', 100, 18),
    point(3, '2026-10-01', 100, 13),
    point(2, '2026-09-30', 100, 10),
    point(1, '2026-09-29', 100, 5),
  ];
  const rows = periodBuckets(history, '2026-10-01', '2026-10-16', true);
  assert.deepEqual(rows.map(b => metricValue(b, 'sales')), [3, null, 5]);
  assert.equal(rows[2].to, '2026-10-16');
});

test('capture time takes priority over snapshot ID within a day', () => {
  const early = { ...point(9, '2026-10-01'), capturedAt: '2026-10-01T08:00:00' };
  const late = { ...point(1, '2026-10-01'), capturedAt: '2026-10-01T18:00:00' };
  const [row] = periodBuckets([late, early], '2026-10-01', '2026-10-01', false);
  assert.equal(row.snapshot, late);
});

test('старые срезы остаются видны через месяц после установки', () => {
  const history = [point(2, '2026-10-10'), point(1, '2026-10-09')];
  const end = latestChartDay([{ history }], '2026-12-24');
  assert.equal(end, '2026-10-10');
  const rows = periodBuckets(history, addDays(end, -6), end, false);
  assert.deepEqual(rows.slice(-2).map(row => row.snapshot.id), [1, 2]);
  assert.ok(periodBuckets(history, '2026-12-01', '2026-12-07', false)
    .every(row => row.snapshot === null));
});

test('сравнение использует общую дату и игнорирует некорректные и будущие срезы', () => {
  const today = '2026-12-24';
  assert.equal(latestChartDay([], today), today);
  assert.equal(latestChartDay([
    { history: [point(1, '2026-12-01'), point(2, '2027-01-01')] },
    { history: [point(3, '2026-12-02'), point(4, 'invalid')] },
  ], today), '2026-12-02');
});
