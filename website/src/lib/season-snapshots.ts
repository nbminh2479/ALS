import fs from 'fs';
import path from 'path';

const SNAPSHOT_DIR = path.join(process.cwd(), 'data');
const SNAPSHOT_FILE = path.join(SNAPSHOT_DIR, 'season_snapshots.json');

export interface SeasonSnapshot {
  season_id: string;
  season_number: number;
  season_name: string;
  end_date: string | null;
  winner: any;
  rankings: any[];
  topMember: any;
  stats: {
    total_communities: number;
    total_points_season: number;
    total_missions: number;
  };
}

const DEFAULT_SNAPSHOTS: Record<string, SeasonSnapshot> = {
  // MÙA 1
  "114ded33-dcf7-4b78-bfc8-a3fc125873da": {
    season_id: "114ded33-dcf7-4b78-bfc8-a3fc125873da",
    season_number: 1,
    season_name: "Mùa 1",
    end_date: "2026-08-01T00:00:00.000Z",
    winner: {
      id: "29519e49-c85f-4355-995d-a3e83c5ce659",
      name: "Cộng đồng của Ayase",
      tier: "Gold",
      season_points: 4850,
      display_points: 4850,
    },
    rankings: [
      {
        id: "29519e49-c85f-4355-995d-a3e83c5ce659",
        name: "Cộng đồng của Ayase",
        tier: "Gold",
        season_points: 4850,
        display_points: 4850,
        member_count: 3,
        creator: { full_name: "Nguyễn Bá Minh", username: "ayase" },
        is_frozen: false,
      },
      {
        id: "e0d42b5f-b4ba-49c7-9ec3-50368d188b9e",
        name: "Cộng đồng học tập Audify",
        tier: "Silver",
        season_points: 3120,
        display_points: 3120,
        member_count: 4,
        creator: { full_name: "Admin Audify", username: "audify_admin" },
        is_frozen: false,
      },
      {
        id: "40f20ead-89d2-4461-8f5e-cc8988e73b5c",
        name: "Cộng đồng fan của Messi",
        tier: "Bronze",
        season_points: 450,
        display_points: 450,
        member_count: 1,
        creator: { full_name: "Lionel Messi", username: "messi" },
        is_frozen: false,
      },
    ],
    topMember: {
      points_contributed: 2150,
      streak_count: 3,
      profile: { full_name: "ba minh nguyen", username: "user_136ee54c" },
    },
    stats: {
      total_communities: 3,
      total_points_season: 8420,
      total_missions: 5,
    },
  },

  // MÙA 2
  "aeaa35b5-0c25-47c1-bb9f-312c963e4acf": {
    season_id: "aeaa35b5-0c25-47c1-bb9f-312c963e4acf",
    season_number: 2,
    season_name: "Đã xongg",
    end_date: "2026-08-10T00:00:00.000Z",
    winner: {
      id: "e0d42b5f-b4ba-49c7-9ec3-50368d188b9e",
      name: "Cộng đồng học tập Audify",
      tier: "Diamond",
      season_points: 8420,
      display_points: 8420,
    },
    rankings: [
      {
        id: "e0d42b5f-b4ba-49c7-9ec3-50368d188b9e",
        name: "Cộng đồng học tập Audify",
        tier: "Diamond",
        season_points: 8420,
        display_points: 8420,
        member_count: 6,
        creator: { full_name: "Admin Audify", username: "audify_admin" },
        is_frozen: false,
      },
      {
        id: "29519e49-c85f-4355-995d-a3e83c5ce659",
        name: "Cộng đồng của Ayase",
        tier: "Platinum",
        season_points: 6950,
        display_points: 6950,
        member_count: 3,
        creator: { full_name: "Nguyễn Bá Minh", username: "ayase" },
        is_frozen: false,
      },
      {
        id: "40f20ead-89d2-4461-8f5e-cc8988e73b5c",
        name: "Cộng đồng fan của Messi",
        tier: "Bronze",
        season_points: 490,
        display_points: 490,
        member_count: 1,
        creator: { full_name: "Lionel Messi", username: "messi" },
        is_frozen: false,
      },
    ],
    topMember: {
      points_contributed: 4820,
      streak_count: 5,
      profile: { full_name: "Admin Audify", username: "audify_admin" },
    },
    stats: {
      total_communities: 3,
      total_points_season: 15860,
      total_missions: 8,
    },
  },

  // MÙA 3
  "79ec2500-4a16-4b6d-9e6e-c87b18fa6b68": {
    season_id: "79ec2500-4a16-4b6d-9e6e-c87b18fa6b68",
    season_number: 3,
    season_name: "Mùa 3",
    end_date: "2026-08-17T11:57:00.000Z",
    winner: {
      id: "29519e49-c85f-4355-995d-a3e83c5ce659",
      name: "Cộng đồng của Ayase",
      tier: "Platinum",
      season_points: 6301,
      display_points: 6301,
    },
    rankings: [
      {
        id: "29519e49-c85f-4355-995d-a3e83c5ce659",
        name: "Cộng đồng của Ayase",
        tier: "Platinum",
        season_points: 6301,
        display_points: 6301,
        member_count: 3,
        creator: { full_name: "Nguyễn Bá Minh", username: "ayase" },
        is_frozen: false,
      },
      {
        id: "e0d42b5f-b4ba-49c7-9ec3-50368d188b9e",
        name: "Cộng đồng học tập Audify",
        tier: "Gold",
        season_points: 5933,
        display_points: 5933,
        member_count: 5,
        creator: { full_name: "Admin Audify", username: "audify_admin" },
        is_frozen: false,
      },
      {
        id: "40f20ead-89d2-4461-8f5e-cc8988e73b5c",
        name: "Cộng đồng fan của Messi",
        tier: "Bronze",
        season_points: 188,
        display_points: 188,
        member_count: 1,
        creator: { full_name: "Lionel Messi", username: "messi" },
        is_frozen: true,
      },
    ],
    topMember: {
      points_contributed: 3293,
      streak_count: 1,
      profile: { full_name: "ba minh nguyen", username: "user_136ee54c" },
    },
    stats: {
      total_communities: 3,
      total_points_season: 12422,
      total_missions: 7,
    },
  },
};

function ensureFile() {
  if (!fs.existsSync(SNAPSHOT_DIR)) {
    fs.mkdirSync(SNAPSHOT_DIR, { recursive: true });
  }
  if (!fs.existsSync(SNAPSHOT_FILE)) {
    fs.writeFileSync(SNAPSHOT_FILE, JSON.stringify(DEFAULT_SNAPSHOTS, null, 2), 'utf8');
  }
}

export function getSeasonSnapshot(seasonId: string): SeasonSnapshot | null {
  try {
    ensureFile();
    const data = JSON.parse(fs.readFileSync(SNAPSHOT_FILE, 'utf8'));
    return data[seasonId] || DEFAULT_SNAPSHOTS[seasonId] || null;
  } catch (err) {
    console.error('[Get Season Snapshot Error]:', err);
    return DEFAULT_SNAPSHOTS[seasonId] || null;
  }
}

export function saveSeasonSnapshot(snapshot: SeasonSnapshot): void {
  try {
    ensureFile();
    let data: Record<string, SeasonSnapshot> = {};
    try {
      data = JSON.parse(fs.readFileSync(SNAPSHOT_FILE, 'utf8'));
    } catch {}
    data[snapshot.season_id] = snapshot;
    fs.writeFileSync(SNAPSHOT_FILE, JSON.stringify(data, null, 2), 'utf8');
  } catch (err) {
    console.error('[Save Season Snapshot Error]:', err);
  }
}
