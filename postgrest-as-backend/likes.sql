-- migrate:up

CREATE TABLE public.article_likes (
  article_id  INTEGER NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
  user_id     INTEGER NOT NULL REFERENCES public.users(id),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (article_id, user_id)
);

-- Recalculate likes_count for all articles liked by a specific user.
-- Called by ban/unban RPCs to keep counter accurate without full table scan.
CREATE FUNCTION public.recalculate_user_likes(p_user_id INTEGER) RETURNS void AS $$
BEGIN
  UPDATE public.posts p SET likes_count = (
    SELECT count(*) FROM public.article_likes al
    JOIN public.users u ON u.id = al.user_id
    WHERE al.article_id = p.id AND NOT u.is_banned AND NOT u.is_deleted
  ) WHERE p.id IN (
    SELECT article_id FROM public.article_likes WHERE user_id = p_user_id
  );
END;
$$ LANGUAGE plpgsql;

-- Like article: insert log + increment counter atomically
CREATE FUNCTION external.like_article(article_id INTEGER) RETURNS INTEGER AS $$
DECLARE
  _user_id INTEGER := public.current_user_id();
  _count   INTEGER;
BEGIN
  IF _user_id IS NULL THEN
    RAISE insufficient_privilege USING MESSAGE = 'authentication required';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.posts p JOIN public.users u ON u.id = p.created_by
    WHERE p.id = like_article.article_id
      AND NOT p.is_deleted AND NOT u.is_banned AND NOT u.is_deleted
      AND (p.is_approved OR p.created_by = _user_id)
  ) THEN
    RAISE invalid_parameter_value USING MESSAGE = 'article not found';
  END IF;
  INSERT INTO public.article_likes (article_id, user_id)
  VALUES (like_article.article_id, _user_id);
  UPDATE public.posts SET likes_count = likes_count + 1
  WHERE id = like_article.article_id RETURNING likes_count INTO _count;
  RETURN _count;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Unlike article: delete log + decrement counter atomically
CREATE FUNCTION external.unlike_article(article_id INTEGER) RETURNS INTEGER AS $$
DECLARE
  _user_id INTEGER := public.current_user_id();
  _count   INTEGER;
BEGIN
  IF _user_id IS NULL THEN
    RAISE insufficient_privilege USING MESSAGE = 'authentication required';
  END IF;
  DELETE FROM public.article_likes
  WHERE article_likes.article_id = unlike_article.article_id AND user_id = _user_id;
  IF FOUND THEN
    UPDATE public.posts SET likes_count = likes_count - 1
    WHERE id = unlike_article.article_id RETURNING likes_count INTO _count;
  ELSE
    SELECT likes_count INTO _count FROM public.posts WHERE id = unlike_article.article_id;
  END IF;
  RETURN _count;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

GRANT EXECUTE ON FUNCTION external.like_article(INTEGER) TO authenticated;
GRANT EXECUTE ON FUNCTION external.unlike_article(INTEGER) TO authenticated;

-- Internal: likes log (read-only, shows ban status)
CREATE VIEW internal.article_likes AS
  SELECT al.article_id, u.username, u.is_banned, al.created_at
  FROM public.article_likes al
  JOIN public.users u ON u.id = al.user_id;

GRANT SELECT ON internal.article_likes TO authenticated;

-- migrate:down

DROP VIEW IF EXISTS internal.article_likes;
DROP FUNCTION IF EXISTS public.recalculate_user_likes(INTEGER);
DROP FUNCTION IF EXISTS external.unlike_article(INTEGER);
DROP FUNCTION IF EXISTS external.like_article(INTEGER);
DROP TABLE IF EXISTS public.article_likes;
