SELECT docs.recording_id AS recording_id,
       docs.terms_id AS terms_id,
       docs.kind AS kind,
       docs.recording_created_at AS recording_created_at,
       docs.publish_at AS publish_at,
       docs.unpublish_at AS unpublish_at
FROM %{libraries} libraries
INNER JOIN %{recordings} root_recordings
  ON root_recordings.recordable_type = ?
 AND root_recordings.recordable_id = libraries.id
 AND root_recordings.parent_recording_id IS NULL
 AND %{kept_root}
LEFT JOIN LATERAL (
  SELECT terms_recordings.id AS recording_id,
         terms_recordings.recordable_id AS terms_id,
         terms.kind AS kind,
         terms_recordings.created_at AS recording_created_at,
         publishables.publish_at AS publish_at,
         publishables.unpublish_at AS unpublish_at
  FROM %{recordings} terms_recordings
  INNER JOIN %{terms} terms ON terms.id = terms_recordings.recordable_id
  INNER JOIN LATERAL (
    SELECT child.recordable_id
    FROM %{recordings} child
    WHERE child.parent_recording_id = terms_recordings.id
      AND child.recordable_type = ?
      AND %{kept}
    ORDER BY child.id ASC
    LIMIT 1
  ) first_child ON TRUE
  INNER JOIN %{publishables} publishables ON publishables.id = first_child.recordable_id
  WHERE terms_recordings.root_recording_id = root_recordings.id
    AND terms_recordings.recordable_type = ?
    AND %{kept_terms}
    AND publishables.status = 'published'
    AND (publishables.unpublish_at IS NULL OR publishables.unpublish_at > ?)
) docs ON TRUE
WHERE libraries.id = (
  SELECT ordered_libraries.id FROM %{libraries} ordered_libraries
  ORDER BY ordered_libraries.id ASC LIMIT 1
)
