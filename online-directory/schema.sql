CREATE TABLE IF NOT EXISTS rooms (
  id TEXT PRIMARY KEY, token TEXT NOT NULL, address TEXT NOT NULL, port INTEGER NOT NULL,
  name TEXT NOT NULL, players INTEGER NOT NULL, mode INTEGER NOT NULL, map TEXT NOT NULL,
  protocol INTEGER NOT NULL, country TEXT NOT NULL, region TEXT NOT NULL, expires INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS rooms_expiry ON rooms(expires);
CREATE INDEX IF NOT EXISTS rooms_protocol ON rooms(protocol,expires);
CREATE INDEX IF NOT EXISTS rooms_address ON rooms(address,expires);
CREATE TABLE IF NOT EXISTS workshop_addons(id TEXT PRIMARY KEY,name TEXT NOT NULL,description TEXT NOT NULL,kind TEXT NOT NULL,preview TEXT NOT NULL,author TEXT NOT NULL,created INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS workshop_chunks(addon TEXT NOT NULL,part INTEGER NOT NULL,payload TEXT NOT NULL,PRIMARY KEY(addon,part));
CREATE TABLE IF NOT EXISTS workshop_ratings(addon TEXT NOT NULL,install TEXT NOT NULL,stars INTEGER NOT NULL,PRIMARY KEY(addon,install));
CREATE TABLE IF NOT EXISTS workshop_reports(addon TEXT NOT NULL,install TEXT NOT NULL,reason TEXT NOT NULL,detail TEXT NOT NULL,created INTEGER NOT NULL,PRIMARY KEY(addon,install));
CREATE TABLE IF NOT EXISTS workshop_limits(ip TEXT NOT NULL,hour INTEGER NOT NULL,kind TEXT NOT NULL,count INTEGER NOT NULL,PRIMARY KEY(ip,hour,kind));
