-- migrate:up

CREATE TABLE public.posts (
  id           SERIAL PRIMARY KEY,
  title        TEXT NOT NULL,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_by   INTEGER NOT NULL DEFAULT public.current_user_id() REFERENCES public.users(id),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_by   INTEGER NOT NULL DEFAULT public.current_user_id() REFERENCES public.users(id),
  is_approved  BOOLEAN NOT NULL DEFAULT false,
  is_deleted   BOOLEAN NOT NULL DEFAULT false,
  views        INTEGER NOT NULL DEFAULT 0,
  likes_count  INTEGER NOT NULL DEFAULT 0
);

-- Auto-set updated_at/updated_by on UPDATE
CREATE FUNCTION public.posts_set_updated() RETURNS TRIGGER AS $$
DECLARE
  _user_id INTEGER := public.current_user_id();
BEGIN
  NEW.updated_at := now();
  IF _user_id IS NOT NULL THEN
    NEW.updated_by := _user_id;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER posts_set_updated
  BEFORE UPDATE ON public.posts
  FOR EACH ROW EXECUTE FUNCTION public.posts_set_updated();

-- Article moderation history
CREATE TABLE public.article_moderation (
  id           SERIAL PRIMARY KEY,
  article_id   INTEGER NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
  comment      TEXT,
  is_approved  BOOLEAN NOT NULL,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_by   INTEGER NOT NULL DEFAULT public.current_user_id() REFERENCES public.users(id),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_by   INTEGER NOT NULL DEFAULT public.current_user_id() REFERENCES public.users(id)
);

-- Sync moderation decision to posts.is_approved
CREATE FUNCTION public.sync_article_approval() RETURNS TRIGGER AS $$
BEGIN
  UPDATE public.posts SET is_approved = NEW.is_approved WHERE id = NEW.article_id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER sync_approval
  AFTER INSERT OR UPDATE ON public.article_moderation
  FOR EACH ROW EXECUTE FUNCTION public.sync_article_approval();

CREATE FUNCTION public.article_moderation_set_updated() RETURNS TRIGGER AS $$
DECLARE
  _user_id INTEGER := public.current_user_id();
BEGIN
  NEW.updated_at := now();
  IF _user_id IS NOT NULL THEN
    NEW.updated_by := _user_id;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER article_moderation_set_updated
  BEFORE UPDATE ON public.article_moderation
  FOR EACH ROW EXECUTE FUNCTION public.article_moderation_set_updated();

-- ===========================================
-- External: articles view (filtered by role + scopes)
-- ===========================================

CREATE VIEW external.articles AS
  SELECT p.id, p.title, u.username AS author,
         p.created_at, p.updated_at, p.views, p.likes_count
  FROM public.posts p
  JOIN public.users u ON u.id = p.created_by
  WHERE NOT p.is_deleted AND NOT u.is_banned AND NOT u.is_deleted
    AND (public.has_scope('moderation:write')
         OR p.is_approved = true
         OR p.created_by = public.current_user_id());

CREATE FUNCTION external.articles_insert() RETURNS TRIGGER AS $$
BEGIN
  IF NOT public.has_scope('articles:write') THEN
    RAISE insufficient_privilege USING MESSAGE = 'articles:write scope required';
  END IF;
  INSERT INTO public.posts (title) VALUES (NEW.title)
  RETURNING id, title, created_at, updated_at, views, likes_count
  INTO NEW.id, NEW.title, NEW.created_at, NEW.updated_at, NEW.views, NEW.likes_count;
  SELECT username INTO NEW.author FROM public.users WHERE id = public.current_user_id();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER articles_insert
  INSTEAD OF INSERT ON external.articles
  FOR EACH ROW EXECUTE FUNCTION external.articles_insert();

CREATE FUNCTION external.articles_update() RETURNS TRIGGER AS $$
BEGIN
  IF NOT public.has_scope('articles:write') THEN
    RAISE insufficient_privilege USING MESSAGE = 'articles:write scope required';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.posts WHERE id = OLD.id
      AND (created_by = public.current_user_id() OR public.has_scope('moderation:write'))
  ) THEN
    RAISE insufficient_privilege USING MESSAGE = 'not the article owner';
  END IF;
  UPDATE public.posts SET title = NEW.title WHERE id = OLD.id;
  SELECT p.id, p.title, u.username, p.created_at, p.updated_at, p.views, p.likes_count
  INTO NEW.id, NEW.title, NEW.author, NEW.created_at, NEW.updated_at, NEW.views, NEW.likes_count
  FROM public.posts p JOIN public.users u ON u.id = p.created_by WHERE p.id = OLD.id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER articles_update
  INSTEAD OF UPDATE ON external.articles
  FOR EACH ROW EXECUTE FUNCTION external.articles_update();

-- Soft delete (sets is_deleted=true instead of removing)
CREATE FUNCTION external.articles_delete() RETURNS TRIGGER AS $$
BEGIN
  IF NOT public.has_scope('articles:write') THEN
    RAISE insufficient_privilege USING MESSAGE = 'articles:write scope required';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.posts WHERE id = OLD.id
      AND (created_by = public.current_user_id() OR public.has_scope('moderation:write'))
  ) THEN
    RAISE insufficient_privilege USING MESSAGE = 'not the article owner';
  END IF;
  UPDATE public.posts SET is_deleted = true WHERE id = OLD.id;
  RETURN OLD;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER articles_delete
  INSTEAD OF DELETE ON external.articles
  FOR EACH ROW EXECUTE FUNCTION external.articles_delete();

GRANT SELECT ON external.articles TO anonymous;
GRANT SELECT, INSERT, UPDATE, DELETE ON external.articles TO authenticated;

-- ===========================================
-- Internal: articles view (unfiltered, all flags visible)
-- ===========================================

CREATE VIEW internal.articles AS
  SELECT p.id, p.title, u.username AS author,
         p.is_approved, p.is_deleted, p.views, p.likes_count,
         p.created_at, p.updated_at
  FROM public.posts p
  JOIN public.users u ON u.id = p.created_by;

CREATE FUNCTION internal.articles_insert() RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.posts (title) VALUES (NEW.title)
  RETURNING id, title, is_approved, is_deleted, views, likes_count, created_at, updated_at
  INTO NEW.id, NEW.title, NEW.is_approved, NEW.is_deleted, NEW.views, NEW.likes_count, NEW.created_at, NEW.updated_at;
  SELECT username INTO NEW.author FROM public.users WHERE id = public.current_user_id();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER articles_insert
  INSTEAD OF INSERT ON internal.articles
  FOR EACH ROW EXECUTE FUNCTION internal.articles_insert();

CREATE FUNCTION internal.articles_update() RETURNS TRIGGER AS $$
BEGIN
  UPDATE public.posts SET title = COALESCE(NEW.title, OLD.title) WHERE id = OLD.id;
  SELECT p.id, p.title, u.username, p.is_approved, p.is_deleted, p.views, p.likes_count, p.created_at, p.updated_at
  INTO NEW.id, NEW.title, NEW.author, NEW.is_approved, NEW.is_deleted, NEW.views, NEW.likes_count, NEW.created_at, NEW.updated_at
  FROM public.posts p JOIN public.users u ON u.id = p.created_by WHERE p.id = OLD.id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER articles_update
  INSTEAD OF UPDATE ON internal.articles
  FOR EACH ROW EXECUTE FUNCTION internal.articles_update();

CREATE FUNCTION internal.articles_delete() RETURNS TRIGGER AS $$
BEGIN
  DELETE FROM public.posts WHERE id = OLD.id;
  RETURN OLD;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER articles_delete
  INSTEAD OF DELETE ON internal.articles
  FOR EACH ROW EXECUTE FUNCTION internal.articles_delete();

GRANT SELECT, INSERT, UPDATE, DELETE ON internal.articles TO authenticated;

-- Internal: article moderation view
CREATE VIEW internal.article_moderation AS
  SELECT m.id, m.article_id, m.comment, m.is_approved,
         u.username AS moderator, m.created_at, m.updated_at
  FROM public.article_moderation m
  JOIN public.users u ON u.id = m.created_by
  WHERE public.has_scope('moderation:write');

CREATE FUNCTION internal.article_moderation_insert() RETURNS TRIGGER AS $$
BEGIN
  IF NOT public.has_scope('moderation:write') THEN
    RAISE insufficient_privilege USING MESSAGE = 'moderation:write scope required';
  END IF;
  INSERT INTO public.article_moderation (article_id, comment, is_approved)
  VALUES (NEW.article_id, NEW.comment, NEW.is_approved)
  RETURNING id, article_id, comment, is_approved, created_at, updated_at
  INTO NEW.id, NEW.article_id, NEW.comment, NEW.is_approved, NEW.created_at, NEW.updated_at;
  SELECT username INTO NEW.moderator FROM public.users WHERE id = public.current_user_id();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER article_moderation_insert
  INSTEAD OF INSERT ON internal.article_moderation
  FOR EACH ROW EXECUTE FUNCTION internal.article_moderation_insert();

GRANT SELECT, INSERT ON internal.article_moderation TO authenticated;

-- migrate:down

DROP VIEW IF EXISTS internal.article_moderation CASCADE;
DROP VIEW IF EXISTS internal.articles CASCADE;
DROP VIEW IF EXISTS external.articles CASCADE;
DROP TABLE IF EXISTS public.article_moderation;
DROP TABLE IF EXISTS public.posts;
