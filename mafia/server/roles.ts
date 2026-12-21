// @ts-nocheck


const ROLES = {
  mafia:      {n: "마피아", team: "mafia", act: "kill", d: "밤마다 마피아끼리 의논해 한 명을 처치한다."},
  spy:        {n: "스파이", team: "mafia", act: "spy", d: "밤에 한 명의 직업을 알아낸다. 마피아를 찾으면 접선해 마피아 대화에 합류한다."},
  madam:      {n: "마담", team: "mafia", act: "seduce", d: "밤에 한 명을 유혹해 그날 밤 능력을 봉인하고, 다음 날 투표를 막는다."},
  blackmailer:{n: "협박범", team: "mafia", act: "silence", d: "밤에 한 명을 협박해 다음 날 말을 못 하게 한다."},
  citizen:    {n: "시민", team: "citizen", act: null, d: "특별한 능력은 없다. 추리와 투표로 마을을 지켜라."},
  police:     {n: "경찰", team: "citizen", act: "investigate", d: "밤에 한 명을 조사해 마피아 팀인지 알아낸다."},
  doctor:     {n: "의사", team: "citizen", act: "heal", d: "밤에 한 명을 치료한다. 그 사람이 습격당하면 살려낸다."},
  soldier:    {n: "군인", team: "citizen", act: null, d: "마피아의 습격을 한 번 버텨낸다."},
  politician: {n: "정치인", team: "citizen", act: null, d: "투표 시 2표를 행사한다. 투표로 처형되지 않는다."},
  medium:     {n: "영매", team: "citizen", act: "medium", d: "밤에 죽은 사람 한 명의 직업을 알아낸다. 죽은 자의 대화를 들을 수 있다."},
  reporter:   {n: "기자", team: "citizen", act: "scoop", once: true, d: "한 번, 한 명의 직업을 다음 날 아침 마을 전체에 특종으로 공개한다."},
  detective:  {n: "사립탐정", team: "citizen", act: "track", d: "밤에 한 명을 미행해 그가 누구에게 능력을 썼는지 알아낸다."},
  thug:       {n: "건달", team: "citizen", act: "threaten", d: "밤에 한 명을 위협해 다음 날 투표하지 못하게 한다."},
  priest:     {n: "성직자", team: "citizen", act: "revive", once: true, d: "한 번, 죽은 사람 한 명을 부활시킨다."},
  terrorist:  {n: "테러리스트", team: "citizen", act: "bomb", d: "밤에 동반 대상을 지정한다. 투표로 처형되면 그 대상과 함께 죽는다."},
  judge:      {n: "판사", team: "citizen", act: null, d: "찬반 투표에서 판사의 한 표는 3표로 계산된다."},
  bodyguard:  {n: "경호원", team: "citizen", act: "guard", d: "밤에 한 명을 경호한다. 그가 습격당하면 대신 싸우다 죽는다."},
  jester:     {n: "광대", team: "neutral", act: null, d: "투표로 처형당하면 혼자 승리한다."},
  killer:     {n: "연쇄살인마", team: "neutral", act: "kill2", d: "밤마다 한 명을 죽인다. 혼자 살아남으면 승리. 마피아 습격에 면역."},
  survivor:   {n: "생존자", team: "neutral", act: "vest", d: "방탄조끼 2개. 밤에 입으면 습격을 막는다. 끝까지 살아남으면 승리(공동)."},
};
const TEAM_NAME = {mafia: "마피아 팀", citizen: "시민 팀", neutral: "중립"};
const ACT_LABEL = {kill: "처치", spy: "염탐", seduce: "유혹", silence: "협박", investigate: "조사", heal: "치료",
  medium: "교령", scoop: "취재", track: "미행", threaten: "위협", revive: "부활", bomb: "동반 지정", guard: "경호", kill2: "살인", vest: "조끼 착용"};
// 죽은 사람을 대상으로 하는 행동
const DEAD_TARGET = new Set(["medium", "revive"]);
const SELF_ONLY = new Set(["vest"]);

function dealRoles(n) {
  const nm = Math.max(1, Math.floor(n / 4));
  const mafiaExtra = ["spy", "madam", "blackmailer"];
  const cit = ["police", "doctor", "soldier", "politician", "medium", "reporter", "detective", "thug", "priest", "terrorist", "judge", "bodyguard"];
  const neu = ["jester", "killer", "survivor"];
  const sh = a => a.map(v => [Math.random(), v]).sort((x, y) => x[0] - y[0]).map(v => v[1]);
  const out = ["mafia"];
  const me = sh(mafiaExtra);
  for (let i = 1; i < nm; i++) out.push(i === 1 ? "mafia" : me.pop());
  if (n >= 7) out.push(sh(neu)[0]);
  // 핵심 시민 우선
  const core = ["police", "doctor"];
  const rest = sh(cit.filter(c => !core.includes(c)));
  const pool = core.concat(rest);
  while (out.length < n) out.push(pool.length ? pool.shift() : "citizen");
  if (n >= 9 && out.indexOf("citizen") < 0) out[out.length - 1] = "citizen";
  return sh(out);
}

export { ROLES, TEAM_NAME, ACT_LABEL, DEAD_TARGET, SELF_ONLY, dealRoles };
