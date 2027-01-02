// GÉNÉRÉ par `pnpm db:types` depuis le schéma Postgres local.
// Ne pas éditer : le schéma est la source de vérité, les types en découlent.

export type Json = string | number | boolean | null | { [key: string]: Json | undefined } | Json[]

export type Database = {
  
  "public": {
          Tables: {
            "account_deletion_events": {
                  Row: {
                    "children_count": number,"deleted_by": string,"id": string,"occurred_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "children_count": number,"deleted_by": string,"id"?: string,"occurred_at"?: string
                  }
                  Update: {
                    "children_count"?: number,"deleted_by"?: string,"id"?: string,"occurred_at"?: string
                  }
                  Relationships: [
                    
                  ]
                },"admin_audit_log": {
                  Row: {
                    "action": string,"actor_id": string | null,"details": Json | null,"entity_id": string | null,"entity_type": string,"id": string,"occurred_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "action": string,"actor_id"?: string | null,"details"?: Json | null,"entity_id"?: string | null,"entity_type": string,"id"?: string,"occurred_at"?: string
                  }
                  Update: {
                    "action"?: string,"actor_id"?: string | null,"details"?: Json | null,"entity_id"?: string | null,"entity_type"?: string,"id"?: string,"occurred_at"?: string
                  }
                  Relationships: [
                    
                  ]
                },"app_settings": {
                  Row: {
                    "description": string | null,"editor": Json | null,"key": string,"updated_at": string,"value": NonNullable<Json>
                  }
                  ComputedFields: never
                  Insert: {
                    "description"?: string | null,"editor"?: Json | null,"key": string,"updated_at"?: string,"value": NonNullable<Json>
                  }
                  Update: {
                    "description"?: string | null,"editor"?: Json | null,"key"?: string,"updated_at"?: string,"value"?: NonNullable<Json>
                  }
                  Relationships: [
                    
                  ]
                },"app_time_offsets": {
                  Row: {
                    "offset_seconds": number,"parent_id": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "offset_seconds"?: number,"parent_id": string,"updated_at"?: string
                  }
                  Update: {
                    "offset_seconds"?: number,"parent_id"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "app_time_offsets_parent_id_fkey"
      columns: ["parent_id"]
isOneToOne: true
      referencedRelation: "parents"
      referencedColumns: ["id"]
    }
                  ]
                },"attempt_sessions": {
                  Row: {
                    "child_id": string,"ended_at": string | null,"id": string,"kind": Database["public"]['Enums']["attempt_session_kind"],"level_code": string | null,"result": NonNullable<Json>,"started_at": string,"subject_code": string | null,"text_id": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "child_id": string,"ended_at"?: string | null,"id"?: string,"kind": Database["public"]['Enums']["attempt_session_kind"],"level_code"?: string | null,"result"?: NonNullable<Json>,"started_at": string,"subject_code"?: string | null,"text_id"?: string | null
                  }
                  Update: {
                    "child_id"?: string,"ended_at"?: string | null,"id"?: string,"kind"?: Database["public"]['Enums']["attempt_session_kind"],"level_code"?: string | null,"result"?: NonNullable<Json>,"started_at"?: string,"subject_code"?: string | null,"text_id"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "attempt_sessions_child_id_fkey"
      columns: ["child_id"]
isOneToOne: false
      referencedRelation: "children"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "attempt_sessions_level_code_fkey"
      columns: ["level_code"]
isOneToOne: false
      referencedRelation: "school_levels"
      referencedColumns: ["code"]
    },{
      foreignKeyName: "attempt_sessions_subject_code_fkey"
      columns: ["subject_code"]
isOneToOne: false
      referencedRelation: "subjects"
      referencedColumns: ["code"]
    },{
      foreignKeyName: "attempt_sessions_text_id_fkey"
      columns: ["text_id"]
isOneToOne: false
      referencedRelation: "texts"
      referencedColumns: ["id"]
    }
                  ]
                },"attempts": {
                  Row: {
                    "answer": Json | null,"answered_at": string | null,"attempt_no": number,"child_id": string,"client_elapsed_ms": number | null,"exercise_id": string,"hints_used": number,"id": string,"is_correct": boolean,"item_index": number,"outcome": Database["public"]['Enums']["attempt_outcome"],"session_id": string,"started_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "answer"?: Json | null,"answered_at"?: string | null,"attempt_no": number,"child_id": string,"client_elapsed_ms"?: number | null,"exercise_id": string,"hints_used"?: number,"id"?: string,"is_correct": boolean,"item_index"?: number,"outcome"?: Database["public"]['Enums']["attempt_outcome"],"session_id": string,"started_at": string
                  }
                  Update: {
                    "answer"?: Json | null,"answered_at"?: string | null,"attempt_no"?: number,"child_id"?: string,"client_elapsed_ms"?: number | null,"exercise_id"?: string,"hints_used"?: number,"id"?: string,"is_correct"?: boolean,"item_index"?: number,"outcome"?: Database["public"]['Enums']["attempt_outcome"],"session_id"?: string,"started_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "attempts_child_id_fkey"
      columns: ["child_id"]
isOneToOne: false
      referencedRelation: "children"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "attempts_exercise_id_fkey"
      columns: ["exercise_id"]
isOneToOne: false
      referencedRelation: "exercises"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "attempts_session_id_fkey"
      columns: ["session_id"]
isOneToOne: false
      referencedRelation: "attempt_sessions"
      referencedColumns: ["id"]
    }
                  ]
                },"avatar_items": {
                  Row: {
                    "category": string,"created_at": string,"key": string,"label": NonNullable<Json>,"shape_key": string,"sort_order": number,"status": Database["public"]['Enums']["content_status"],"unlock_badge_code": string | null,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "category": string,"created_at"?: string,"key": string,"label": NonNullable<Json>,"shape_key": string,"sort_order"?: number,"status"?: Database["public"]['Enums']["content_status"],"unlock_badge_code"?: string | null,"updated_at"?: string
                  }
                  Update: {
                    "category"?: string,"created_at"?: string,"key"?: string,"label"?: NonNullable<Json>,"shape_key"?: string,"sort_order"?: number,"status"?: Database["public"]['Enums']["content_status"],"unlock_badge_code"?: string | null,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "avatar_items_unlock_badge_code_fkey"
      columns: ["unlock_badge_code"]
isOneToOne: false
      referencedRelation: "badges"
      referencedColumns: ["code"]
    }
                  ]
                },"avatar_messages": {
                  Row: {
                    "child_id": string,"id": string,"message_key": string,"params": NonNullable<Json>,"replied_at": string | null,"reply_choice": string | null,"shown_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "child_id": string,"id"?: string,"message_key": string,"params"?: NonNullable<Json>,"replied_at"?: string | null,"reply_choice"?: string | null,"shown_at": string
                  }
                  Update: {
                    "child_id"?: string,"id"?: string,"message_key"?: string,"params"?: NonNullable<Json>,"replied_at"?: string | null,"reply_choice"?: string | null,"shown_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "avatar_messages_child_id_fkey"
      columns: ["child_id"]
isOneToOne: false
      referencedRelation: "children"
      referencedColumns: ["id"]
    }
                  ]
                },"badges": {
                  Row: {
                    "code": string,"description": NonNullable<Json>,"icon_name": string,"is_demo": boolean,"label": NonNullable<Json>,"rule": Json | null,"rule_schema_version": number,"sort_order": number,"status": Database["public"]['Enums']["content_status"]
                  }
                  ComputedFields: never
                  Insert: {
                    "code": string,"description": NonNullable<Json>,"icon_name": string,"is_demo"?: boolean,"label": NonNullable<Json>,"rule"?: Json | null,"rule_schema_version"?: number,"sort_order"?: number,"status"?: Database["public"]['Enums']["content_status"]
                  }
                  Update: {
                    "code"?: string,"description"?: NonNullable<Json>,"icon_name"?: string,"is_demo"?: boolean,"label"?: NonNullable<Json>,"rule"?: Json | null,"rule_schema_version"?: number,"sort_order"?: number,"status"?: Database["public"]['Enums']["content_status"]
                  }
                  Relationships: [
                    
                  ]
                },"billing_alerts": {
                  Row: {
                    "id": string,"kind": string,"opened_at": string,"parent_id": string | null,"resolved_at": string | null,"stripe_reference": string
                  }
                  ComputedFields: never
                  Insert: {
                    "id"?: string,"kind": string,"opened_at"?: string,"parent_id"?: string | null,"resolved_at"?: string | null,"stripe_reference": string
                  }
                  Update: {
                    "id"?: string,"kind"?: string,"opened_at"?: string,"parent_id"?: string | null,"resolved_at"?: string | null,"stripe_reference"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "billing_alerts_parent_id_fkey"
      columns: ["parent_id"]
isOneToOne: false
      referencedRelation: "parents"
      referencedColumns: ["id"]
    }
                  ]
                },"children": {
                  Row: {
                    "avatar": NonNullable<Json>,"created_at": string,"first_name": string,"id": string,"level_code": string,"parent_id": string,"reading_preferences": NonNullable<Json>
                  }
                  ComputedFields: never
                  Insert: {
                    "avatar"?: NonNullable<Json>,"created_at"?: string,"first_name": string,"id"?: string,"level_code": string,"parent_id": string,"reading_preferences"?: NonNullable<Json>
                  }
                  Update: {
                    "avatar"?: NonNullable<Json>,"created_at"?: string,"first_name"?: string,"id"?: string,"level_code"?: string,"parent_id"?: string,"reading_preferences"?: NonNullable<Json>
                  }
                  Relationships: [
                    {
      foreignKeyName: "children_level_code_fkey"
      columns: ["level_code"]
isOneToOne: false
      referencedRelation: "school_levels"
      referencedColumns: ["code"]
    },{
      foreignKeyName: "children_parent_id_fkey"
      columns: ["parent_id"]
isOneToOne: false
      referencedRelation: "parents"
      referencedColumns: ["id"]
    }
                  ]
                },"consents": {
                  Row: {
                    "child_id": string | null,"consented_at": string,"id": string,"parent_id": string,"privacy_version": string,"terms_version": string
                  }
                  ComputedFields: never
                  Insert: {
                    "child_id"?: string | null,"consented_at"?: string,"id"?: string,"parent_id": string,"privacy_version": string,"terms_version": string
                  }
                  Update: {
                    "child_id"?: string | null,"consented_at"?: string,"id"?: string,"parent_id"?: string,"privacy_version"?: string,"terms_version"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "consents_child_id_fkey"
      columns: ["child_id"]
isOneToOne: false
      referencedRelation: "children"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "consents_parent_id_fkey"
      columns: ["parent_id"]
isOneToOne: false
      referencedRelation: "parents"
      referencedColumns: ["id"]
    }
                  ]
                },"content_revisions": {
                  Row: {
                    "changed_at": string,"changed_by": string | null,"entity_id": string,"entity_type": string,"id": string,"revision": number,"snapshot": NonNullable<Json>
                  }
                  ComputedFields: never
                  Insert: {
                    "changed_at"?: string,"changed_by"?: string | null,"entity_id": string,"entity_type": string,"id"?: string,"revision": number,"snapshot": NonNullable<Json>
                  }
                  Update: {
                    "changed_at"?: string,"changed_by"?: string | null,"entity_id"?: string,"entity_type"?: string,"id"?: string,"revision"?: number,"snapshot"?: NonNullable<Json>
                  }
                  Relationships: [
                    
                  ]
                },"exercises": {
                  Row: {
                    "code": string,"content": NonNullable<Json>,"correct_choice_id": string,"created_at": string,"created_by": string | null,"id": string,"is_demo": boolean,"level_code": string,"publish_at": string | null,"schema_version": number,"status": Database["public"]['Enums']["content_status"],"subject_code": string,"text_id": string | null,"type": Database["public"]['Enums']["exercise_type"],"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "code"?: string,"content": NonNullable<Json>,"correct_choice_id": string,"created_at"?: string,"created_by"?: string | null,"id"?: string,"is_demo"?: boolean,"level_code": string,"publish_at"?: string | null,"schema_version"?: number,"status"?: Database["public"]['Enums']["content_status"],"subject_code": string,"text_id"?: string | null,"type": Database["public"]['Enums']["exercise_type"],"updated_at"?: string
                  }
                  Update: {
                    "code"?: string,"content"?: NonNullable<Json>,"correct_choice_id"?: string,"created_at"?: string,"created_by"?: string | null,"id"?: string,"is_demo"?: boolean,"level_code"?: string,"publish_at"?: string | null,"schema_version"?: number,"status"?: Database["public"]['Enums']["content_status"],"subject_code"?: string,"text_id"?: string | null,"type"?: Database["public"]['Enums']["exercise_type"],"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "exercises_level_code_fkey"
      columns: ["level_code"]
isOneToOne: false
      referencedRelation: "school_levels"
      referencedColumns: ["code"]
    },{
      foreignKeyName: "exercises_subject_code_fkey"
      columns: ["subject_code"]
isOneToOne: false
      referencedRelation: "subjects"
      referencedColumns: ["code"]
    },{
      foreignKeyName: "exercises_text_id_fkey"
      columns: ["text_id"]
isOneToOne: false
      referencedRelation: "texts"
      referencedColumns: ["id"]
    }
                  ]
                },"faq_items": {
                  Row: {
                    "answer": NonNullable<Json>,"created_at": string,"id": string,"question": NonNullable<Json>,"sort_order": number,"status": Database["public"]['Enums']["content_status"],"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "answer": NonNullable<Json>,"created_at"?: string,"id"?: string,"question": NonNullable<Json>,"sort_order"?: number,"status"?: Database["public"]['Enums']["content_status"],"updated_at"?: string
                  }
                  Update: {
                    "answer"?: NonNullable<Json>,"created_at"?: string,"id"?: string,"question"?: NonNullable<Json>,"sort_order"?: number,"status"?: Database["public"]['Enums']["content_status"],"updated_at"?: string
                  }
                  Relationships: [
                    
                  ]
                },"languages": {
                  Row: {
                    "code": string,"is_active": boolean,"is_rtl": boolean,"label": NonNullable<Json>,"sort_order": number
                  }
                  ComputedFields: never
                  Insert: {
                    "code": string,"is_active"?: boolean,"is_rtl"?: boolean,"label": NonNullable<Json>,"sort_order"?: number
                  }
                  Update: {
                    "code"?: string,"is_active"?: boolean,"is_rtl"?: boolean,"label"?: NonNullable<Json>,"sort_order"?: number
                  }
                  Relationships: [
                    
                  ]
                },"legal_documents": {
                  Row: {
                    "body": NonNullable<Json>,"created_at": string,"doc_type": Database["public"]['Enums']["legal_document_type"],"id": string,"published_at": string | null,"title": NonNullable<Json>,"updated_at": string,"version": string
                  }
                  ComputedFields: never
                  Insert: {
                    "body": NonNullable<Json>,"created_at"?: string,"doc_type": Database["public"]['Enums']["legal_document_type"],"id"?: string,"published_at"?: string | null,"title": NonNullable<Json>,"updated_at"?: string,"version": string
                  }
                  Update: {
                    "body"?: NonNullable<Json>,"created_at"?: string,"doc_type"?: Database["public"]['Enums']["legal_document_type"],"id"?: string,"published_at"?: string | null,"title"?: NonNullable<Json>,"updated_at"?: string,"version"?: string
                  }
                  Relationships: [
                    
                  ]
                },"lessons": {
                  Row: {
                    "content": NonNullable<Json>,"created_at": string,"created_by": string | null,"id": string,"is_demo": boolean,"level_code": string,"media_id": string | null,"publish_at": string | null,"schema_version": number,"slug": string,"status": Database["public"]['Enums']["content_status"],"subject_code": string,"title": NonNullable<Json>,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "content": NonNullable<Json>,"created_at"?: string,"created_by"?: string | null,"id"?: string,"is_demo"?: boolean,"level_code": string,"media_id"?: string | null,"publish_at"?: string | null,"schema_version"?: number,"slug": string,"status"?: Database["public"]['Enums']["content_status"],"subject_code": string,"title": NonNullable<Json>,"updated_at"?: string
                  }
                  Update: {
                    "content"?: NonNullable<Json>,"created_at"?: string,"created_by"?: string | null,"id"?: string,"is_demo"?: boolean,"level_code"?: string,"media_id"?: string | null,"publish_at"?: string | null,"schema_version"?: number,"slug"?: string,"status"?: Database["public"]['Enums']["content_status"],"subject_code"?: string,"title"?: NonNullable<Json>,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "lessons_level_code_fkey"
      columns: ["level_code"]
isOneToOne: false
      referencedRelation: "school_levels"
      referencedColumns: ["code"]
    },{
      foreignKeyName: "lessons_media_id_fkey"
      columns: ["media_id"]
isOneToOne: false
      referencedRelation: "media"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "lessons_subject_code_fkey"
      columns: ["subject_code"]
isOneToOne: false
      referencedRelation: "subjects"
      referencedColumns: ["code"]
    }
                  ]
                },"media": {
                  Row: {
                    "alt": NonNullable<Json>,"byte_size": number,"created_at": string,"created_by": string | null,"height": number | null,"id": string,"is_demo": boolean,"mime_type": string,"path": string,"status": Database["public"]['Enums']["content_status"],"updated_at": string,"width": number | null
                  }
                  ComputedFields: never
                  Insert: {
                    "alt": NonNullable<Json>,"byte_size": number,"created_at"?: string,"created_by"?: string | null,"height"?: number | null,"id"?: string,"is_demo"?: boolean,"mime_type": string,"path": string,"status"?: Database["public"]['Enums']["content_status"],"updated_at"?: string,"width"?: number | null
                  }
                  Update: {
                    "alt"?: NonNullable<Json>,"byte_size"?: number,"created_at"?: string,"created_by"?: string | null,"height"?: number | null,"id"?: string,"is_demo"?: boolean,"mime_type"?: string,"path"?: string,"status"?: Database["public"]['Enums']["content_status"],"updated_at"?: string,"width"?: number | null
                  }
                  Relationships: [
                    
                  ]
                },"notifications": {
                  Row: {
                    "created_at": string,"id": string,"kind": string,"parent_id": string,"payload": NonNullable<Json>,"read_at": string | null,"sent_at": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "created_at": string,"id"?: string,"kind": string,"parent_id": string,"payload"?: NonNullable<Json>,"read_at"?: string | null,"sent_at"?: string | null
                  }
                  Update: {
                    "created_at"?: string,"id"?: string,"kind"?: string,"parent_id"?: string,"payload"?: NonNullable<Json>,"read_at"?: string | null,"sent_at"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "notifications_parent_id_fkey"
      columns: ["parent_id"]
isOneToOne: false
      referencedRelation: "parents"
      referencedColumns: ["id"]
    }
                  ]
                },"parent_pin_attempts": {
                  Row: {
                    "failed_count": number,"last_failed_at": string | null,"locked_until": string | null,"parent_id": string
                  }
                  ComputedFields: never
                  Insert: {
                    "failed_count"?: number,"last_failed_at"?: string | null,"locked_until"?: string | null,"parent_id": string
                  }
                  Update: {
                    "failed_count"?: number,"last_failed_at"?: string | null,"locked_until"?: string | null,"parent_id"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "parent_pin_attempts_parent_id_fkey"
      columns: ["parent_id"]
isOneToOne: true
      referencedRelation: "parents"
      referencedColumns: ["id"]
    }
                  ]
                },"parents": {
                  Row: {
                    "created_at": string,"display_name": string | null,"id": string,"is_test_account": boolean,"locale": string,"notification_prefs": NonNullable<Json>,"pin_hash": string | null,"timezone": string
                  }
                  ComputedFields: never
                  Insert: {
                    "created_at"?: string,"display_name"?: string | null,"id": string,"is_test_account"?: boolean,"locale"?: string,"notification_prefs"?: NonNullable<Json>,"pin_hash"?: string | null,"timezone"?: string
                  }
                  Update: {
                    "created_at"?: string,"display_name"?: string | null,"id"?: string,"is_test_account"?: boolean,"locale"?: string,"notification_prefs"?: NonNullable<Json>,"pin_hash"?: string | null,"timezone"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "parents_locale_fkey"
      columns: ["locale"]
isOneToOne: false
      referencedRelation: "languages"
      referencedColumns: ["code"]
    }
                  ]
                },"plans": {
                  Row: {
                    "amount_cents": number | null,"billing_interval": Database["public"]['Enums']["billing_interval"],"code": string,"created_at": string,"currency": string,"features": NonNullable<Json>,"id": string,"is_active": boolean,"is_demo": boolean,"name": NonNullable<Json>,"sort_order": number,"stripe_lookup_key": string | null,"stripe_price_id": string | null,"trial_days": number,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "amount_cents"?: number | null,"billing_interval"?: Database["public"]['Enums']["billing_interval"],"code": string,"created_at"?: string,"currency"?: string,"features"?: NonNullable<Json>,"id"?: string,"is_active"?: boolean,"is_demo"?: boolean,"name": NonNullable<Json>,"sort_order"?: number,"stripe_lookup_key"?: string | null,"stripe_price_id"?: string | null,"trial_days"?: number,"updated_at"?: string
                  }
                  Update: {
                    "amount_cents"?: number | null,"billing_interval"?: Database["public"]['Enums']["billing_interval"],"code"?: string,"created_at"?: string,"currency"?: string,"features"?: NonNullable<Json>,"id"?: string,"is_active"?: boolean,"is_demo"?: boolean,"name"?: NonNullable<Json>,"sort_order"?: number,"stripe_lookup_key"?: string | null,"stripe_price_id"?: string | null,"trial_days"?: number,"updated_at"?: string
                  }
                  Relationships: [
                    
                  ]
                },"reading_progress": {
                  Row: {
                    "child_id": string,"completed_at": string | null,"last_page": number,"pages_seen": (number)[],"pages_total": number,"resource_id": string,"resource_type": string,"started_at": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "child_id": string,"completed_at"?: string | null,"last_page": number,"pages_seen"?: (number)[],"pages_total": number,"resource_id": string,"resource_type": string,"started_at": string,"updated_at": string
                  }
                  Update: {
                    "child_id"?: string,"completed_at"?: string | null,"last_page"?: number,"pages_seen"?: (number)[],"pages_total"?: number,"resource_id"?: string,"resource_type"?: string,"started_at"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "reading_progress_child_id_fkey"
      columns: ["child_id"]
isOneToOne: false
      referencedRelation: "children"
      referencedColumns: ["id"]
    }
                  ]
                },"school_levels": {
                  Row: {
                    "code": string,"cycle": Database["public"]['Enums']["school_cycle"],"is_active": boolean,"label": NonNullable<Json>,"sort_order": number
                  }
                  ComputedFields: never
                  Insert: {
                    "code": string,"cycle": Database["public"]['Enums']["school_cycle"],"is_active"?: boolean,"label": NonNullable<Json>,"sort_order": number
                  }
                  Update: {
                    "code"?: string,"cycle"?: Database["public"]['Enums']["school_cycle"],"is_active"?: boolean,"label"?: NonNullable<Json>,"sort_order"?: number
                  }
                  Relationships: [
                    
                  ]
                },"staff_members": {
                  Row: {
                    "created_at": string,"role": Database["public"]['Enums']["staff_role"],"user_id": string
                  }
                  ComputedFields: never
                  Insert: {
                    "created_at"?: string,"role": Database["public"]['Enums']["staff_role"],"user_id": string
                  }
                  Update: {
                    "created_at"?: string,"role"?: Database["public"]['Enums']["staff_role"],"user_id"?: string
                  }
                  Relationships: [
                    
                  ]
                },"stripe_cancellations": {
                  Row: {
                    "attempts": number,"deleted_at": string,"done_at": string | null,"last_error": string | null,"next_attempt_at": string,"requested_at": string,"stripe_reference": string
                  }
                  ComputedFields: never
                  Insert: {
                    "attempts"?: number,"deleted_at"?: string,"done_at"?: string | null,"last_error"?: string | null,"next_attempt_at"?: string,"requested_at"?: string,"stripe_reference": string
                  }
                  Update: {
                    "attempts"?: number,"deleted_at"?: string,"done_at"?: string | null,"last_error"?: string | null,"next_attempt_at"?: string,"requested_at"?: string,"stripe_reference"?: string
                  }
                  Relationships: [
                    
                  ]
                },"stripe_customers": {
                  Row: {
                    "check_asked_at": string | null,"checkout_token": string | null,"checkout_until": string | null,"created_at": string,"parent_id": string,"stripe_customer_id": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "check_asked_at"?: string | null,"checkout_token"?: string | null,"checkout_until"?: string | null,"created_at"?: string,"parent_id": string,"stripe_customer_id"?: string | null
                  }
                  Update: {
                    "check_asked_at"?: string | null,"checkout_token"?: string | null,"checkout_until"?: string | null,"created_at"?: string,"parent_id"?: string,"stripe_customer_id"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "stripe_customers_parent_id_fkey"
      columns: ["parent_id"]
isOneToOne: true
      referencedRelation: "parents"
      referencedColumns: ["id"]
    }
                  ]
                },"stripe_events": {
                  Row: {
                    "id": string,"received_at": string,"type": string
                  }
                  ComputedFields: never
                  Insert: {
                    "id": string,"received_at"?: string,"type": string
                  }
                  Update: {
                    "id"?: string,"received_at"?: string,"type"?: string
                  }
                  Relationships: [
                    
                  ]
                },"stripe_subscriptions": {
                  Row: {
                    "amount_cents": number | null,"applied_ticket": number,"billing_interval": string | null,"cancel_at": string | null,"checked_at": string | null,"created_at": string,"currency": string | null,"current_period_end": string | null,"paid_until": string | null,"parent_id": string,"plan_code": string | null,"price_lookup_key": string | null,"refunded": boolean,"stripe_created_at": string | null,"stripe_customer_id": string | null,"stripe_status": string,"stripe_subscription_id": string,"trial_end": string | null,"tried_at": string | null,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "amount_cents"?: number | null,"applied_ticket"?: number,"billing_interval"?: string | null,"cancel_at"?: string | null,"checked_at"?: string | null,"created_at"?: string,"currency"?: string | null,"current_period_end"?: string | null,"paid_until"?: string | null,"parent_id": string,"plan_code"?: string | null,"price_lookup_key"?: string | null,"refunded"?: boolean,"stripe_created_at"?: string | null,"stripe_customer_id"?: string | null,"stripe_status": string,"stripe_subscription_id": string,"trial_end"?: string | null,"tried_at"?: string | null,"updated_at"?: string
                  }
                  Update: {
                    "amount_cents"?: number | null,"applied_ticket"?: number,"billing_interval"?: string | null,"cancel_at"?: string | null,"checked_at"?: string | null,"created_at"?: string,"currency"?: string | null,"current_period_end"?: string | null,"paid_until"?: string | null,"parent_id"?: string,"plan_code"?: string | null,"price_lookup_key"?: string | null,"refunded"?: boolean,"stripe_created_at"?: string | null,"stripe_customer_id"?: string | null,"stripe_status"?: string,"stripe_subscription_id"?: string,"trial_end"?: string | null,"tried_at"?: string | null,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "stripe_subscriptions_parent_id_fkey"
      columns: ["parent_id"]
isOneToOne: false
      referencedRelation: "parents"
      referencedColumns: ["id"]
    }
                  ]
                },"student_badges": {
                  Row: {
                    "awarded_at": string,"badge_code": string,"child_id": string
                  }
                  ComputedFields: never
                  Insert: {
                    "awarded_at": string,"badge_code": string,"child_id": string
                  }
                  Update: {
                    "awarded_at"?: string,"badge_code"?: string,"child_id"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "student_badges_badge_code_fkey"
      columns: ["badge_code"]
isOneToOne: false
      referencedRelation: "badges"
      referencedColumns: ["code"]
    },{
      foreignKeyName: "student_badges_child_id_fkey"
      columns: ["child_id"]
isOneToOne: false
      referencedRelation: "children"
      referencedColumns: ["id"]
    }
                  ]
                },"subjects": {
                  Row: {
                    "code": string,"is_active": boolean,"label": NonNullable<Json>,"short_label": Json | null,"sort_order": number
                  }
                  ComputedFields: never
                  Insert: {
                    "code": string,"is_active"?: boolean,"label": NonNullable<Json>,"short_label"?: Json | null,"sort_order"?: number
                  }
                  Update: {
                    "code"?: string,"is_active"?: boolean,"label"?: NonNullable<Json>,"short_label"?: Json | null,"sort_order"?: number
                  }
                  Relationships: [
                    
                  ]
                },"subscriptions": {
                  Row: {
                    "amount_cents": number | null,"billing_interval": string | null,"cancel_at": string | null,"child_count": number,"created_at": string,"currency": string | null,"current_period_end": string | null,"paid_until": string | null,"parent_id": string,"plan_code": string | null,"price_lookup_key": string | null,"refunded": boolean,"status": Database["public"]['Enums']["subscription_status"],"stripe_customer_id": string | null,"stripe_status": string | null,"stripe_subscription_id": string | null,"trial_end": string | null,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "amount_cents"?: number | null,"billing_interval"?: string | null,"cancel_at"?: string | null,"child_count"?: number,"created_at"?: string,"currency"?: string | null,"current_period_end"?: string | null,"paid_until"?: string | null,"parent_id": string,"plan_code"?: string | null,"price_lookup_key"?: string | null,"refunded"?: boolean,"status"?: Database["public"]['Enums']["subscription_status"],"stripe_customer_id"?: string | null,"stripe_status"?: string | null,"stripe_subscription_id"?: string | null,"trial_end"?: string | null,"updated_at"?: string
                  }
                  Update: {
                    "amount_cents"?: number | null,"billing_interval"?: string | null,"cancel_at"?: string | null,"child_count"?: number,"created_at"?: string,"currency"?: string | null,"current_period_end"?: string | null,"paid_until"?: string | null,"parent_id"?: string,"plan_code"?: string | null,"price_lookup_key"?: string | null,"refunded"?: boolean,"status"?: Database["public"]['Enums']["subscription_status"],"stripe_customer_id"?: string | null,"stripe_status"?: string | null,"stripe_subscription_id"?: string | null,"trial_end"?: string | null,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "subscriptions_parent_id_fkey"
      columns: ["parent_id"]
isOneToOne: true
      referencedRelation: "parents"
      referencedColumns: ["id"]
    }
                  ]
                },"texts": {
                  Row: {
                    "body": NonNullable<Json>,"created_at": string,"created_by": string | null,"id": string,"is_demo": boolean,"level_code": string,"media_id": string | null,"publish_at": string | null,"slug": string,"status": Database["public"]['Enums']["content_status"],"subject_code": string,"theme_slug": string,"title": NonNullable<Json>,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "body": NonNullable<Json>,"created_at"?: string,"created_by"?: string | null,"id"?: string,"is_demo"?: boolean,"level_code": string,"media_id"?: string | null,"publish_at"?: string | null,"slug": string,"status"?: Database["public"]['Enums']["content_status"],"subject_code": string,"theme_slug": string,"title": NonNullable<Json>,"updated_at"?: string
                  }
                  Update: {
                    "body"?: NonNullable<Json>,"created_at"?: string,"created_by"?: string | null,"id"?: string,"is_demo"?: boolean,"level_code"?: string,"media_id"?: string | null,"publish_at"?: string | null,"slug"?: string,"status"?: Database["public"]['Enums']["content_status"],"subject_code"?: string,"theme_slug"?: string,"title"?: NonNullable<Json>,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "texts_level_code_fkey"
      columns: ["level_code"]
isOneToOne: false
      referencedRelation: "school_levels"
      referencedColumns: ["code"]
    },{
      foreignKeyName: "texts_media_id_fkey"
      columns: ["media_id"]
isOneToOne: false
      referencedRelation: "media"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "texts_subject_code_fkey"
      columns: ["subject_code"]
isOneToOne: false
      referencedRelation: "subjects"
      referencedColumns: ["code"]
    },{
      foreignKeyName: "texts_theme_slug_fkey"
      columns: ["theme_slug"]
isOneToOne: false
      referencedRelation: "themes"
      referencedColumns: ["slug"]
    }
                  ]
                },"themes": {
                  Row: {
                    "created_at": string,"description": Json | null,"is_active": boolean,"label": NonNullable<Json>,"slug": string,"sort_order": number,"status": Database["public"]['Enums']["content_status"],"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "created_at"?: string,"description"?: Json | null,"is_active"?: boolean,"label": NonNullable<Json>,"slug": string,"sort_order"?: number,"status"?: Database["public"]['Enums']["content_status"],"updated_at"?: string
                  }
                  Update: {
                    "created_at"?: string,"description"?: Json | null,"is_active"?: boolean,"label"?: NonNullable<Json>,"slug"?: string,"sort_order"?: number,"status"?: Database["public"]['Enums']["content_status"],"updated_at"?: string
                  }
                  Relationships: [
                    
                  ]
                },"ui_string_revisions": {
                  Row: {
                    "changed_at": string,"changed_by": string | null,"id": string,"key": string,"lang": string,"previous_value": string | null,"revision": number
                  }
                  ComputedFields: never
                  Insert: {
                    "changed_at"?: string,"changed_by"?: string | null,"id"?: string,"key": string,"lang": string,"previous_value"?: string | null,"revision": number
                  }
                  Update: {
                    "changed_at"?: string,"changed_by"?: string | null,"id"?: string,"key"?: string,"lang"?: string,"previous_value"?: string | null,"revision"?: number
                  }
                  Relationships: [
                    
                  ]
                },"ui_strings": {
                  Row: {
                    "context": string | null,"key": string,"lang": string,"updated_at": string,"value": string
                  }
                  ComputedFields: never
                  Insert: {
                    "context"?: string | null,"key": string,"lang": string,"updated_at"?: string,"value": string
                  }
                  Update: {
                    "context"?: string | null,"key"?: string,"lang"?: string,"updated_at"?: string,"value"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "ui_strings_lang_fkey"
      columns: ["lang"]
isOneToOne: false
      referencedRelation: "languages"
      referencedColumns: ["code"]
    }
                  ]
                }
          }
          Views: {
            [_ in never]: never
          }
          Functions: {
            "access_state":
{ Args: { "p_parent_id"?: string }; Returns: Json
                           },
"account_state":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"app_now":
{ Args: { "p_parent_id"?: string }; Returns: string
                           },
"app_setting_bool":
{ Args: { "p_default": boolean,"p_key": string }; Returns: boolean
                           },
"app_setting_int":
{ Args: { "p_default": number,"p_key": string }; Returns: number
                           },
"app_setting_roles":
{ Args: { "p_default": (Database["public"]['Enums']["staff_role"])[],"p_key": string }; Returns: (Database["public"]['Enums']["staff_role"])[]
                           },
"app_setting_text":
{ Args: { "p_default": string,"p_key": string }; Returns: string
                           },
"apply_stripe_subscription":
{ Args: { "p_parent_id": string,"p_subscription": Json,"p_ticket": number }; Returns: string
                           },
"attach_stripe_customer":
{ Args: { "p_customer": string,"p_parent_id": string,"p_token": string }; Returns: boolean
                           },
"attempt_session_state":
{ Args: { "p_session_id": string }; Returns: Json
                           },
"auth_assurance_level":
{ Args: Record<PropertyKey, never>; Returns: string
                           },
"auth_login_age_seconds":
{ Args: Record<PropertyKey, never>; Returns: number
                           },
"avatar_item_is_unlocked":
{ Args: { "p_child_id": string,"p_item_key": string }; Returns: boolean
                           },
"avatar_message_today":
{ Args: { "p_child_id": string }; Returns: Json
                           },
"award_badges":
{ Args: { "p_child_id": string }; Returns: number
                           },
"badge_rule_is_met":
{ Args: { "p_child_id": string,"p_rule": Json }; Returns: boolean
                           },
"billing_alerts_open":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"child_for_device":
{ Args: { "p_child_id": string }; Returns: Json
                           },
"child_library":
{ Args: { "p_child_id": string,"p_lang"?: string,"p_resource_type"?: string,"p_subject_code"?: string }; Returns: {
              "completed": boolean,"last_page": number,"level_code": string,"pages_read": number,"pages_total": number,"resource_id": string,"resource_type": string,"slug": string,"subject_code": string,"summary": Json,"title": Json
            }[]
                           },
"child_metrics":
{ Args: { "p_child_id": string,"p_session_id"?: string }; Returns: Json
                           },
"child_parent_id":
{ Args: { "p_child_id": string }; Returns: string
                           },
"child_progress":
{ Args: { "p_child_id": string }; Returns: Json
                           },
"child_question_results":
{ Args: { "p_child_id": string,"p_session_id"?: string }; Returns: {
              "abandoned": boolean,"answered": boolean,"elapsed_ms": number,"exercise_id": string,"hints": number,"item_index": number,"solved": boolean,"solved_first_try": boolean,"solved_without_hints": boolean
            }[]
                           },
"child_streak":
{ Args: { "p_child_id": string }; Returns: number
                           },
"child_to_review":
{ Args: { "p_child_id": string,"p_limit"?: number }; Returns: Json
                           },
"children_count_by_level":
{ Args: Record<PropertyKey, never>; Returns: {
              "children": number,"level_code": string
            }[]
                           },
"children_for_device":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"choices_contain_id":
{ Args: { "p_choices": Json,"p_id": string }; Returns: boolean
                           },
"claim_billing_check":
{ Args: { "p_parent_id": string }; Returns: boolean
                           },
"claim_checkout":
{ Args: { "p_parent_id": string }; Returns: Json
                           },
"claim_parent_checks":
{ Args: { "p_parent_id": string }; Returns: string[]
                           },
"claim_stripe_cancellations":
{ Args: { "p_limit"?: number }; Returns: string[]
                           },
"claim_stripe_checks":
{ Args: { "p_limit"?: number }; Returns: string[]
                           },
"close_abandoned_sessions":
{ Args: Record<PropertyKey, never>; Returns: number
                           },
"close_billing_alert":
{ Args: { "p_id": string }; Returns: undefined
                           },
"consent_is_current":
{ Args: { "p_parent_id": string }; Returns: boolean
                           },
"content_coverage":
{ Args: { "p_include_closed"?: boolean }; Returns: {
              "draft_exercises": number,"draft_resources": number,"level_code": string,"level_label": Json,"published_exercises": number,"published_resources": number,"sort_order": number,"subject_code": string,"subject_label": Json
            }[]
                           },
"content_delete_check":
{ Args: { "p_entity": string,"p_id": string }; Returns: string
                           },
"content_import_columns":
{ Args: { "p_kind": string }; Returns: (string)[]
                           },
"content_import_key":
{ Args: { "p_kind": string,"p_row": Json }; Returns: string
                           },
"content_import_row_errors":
{ Args: { "p_kind": string,"p_row": Json,"p_seen_keys": (string)[],"p_update_existing"?: boolean }; Returns: (string)[]
                           },
"content_publish_blocker":
{ Args: { "p_entity": string,"p_row": Json }; Returns: string
                           },
"content_publish_check":
{ Args: { "p_entity": string,"p_id": string }; Returns: string
                           },
"content_schema":
{ Args: { "p_kind": string,"p_version": number }; Returns: Json
                           },
"content_title_snapshot":
{ Args: { "p_row": Json }; Returns: string
                           },
"content_was_published":
{ Args: { "p_entity": string,"p_id": string }; Returns: boolean
                           },
"current_legal_version":
{ Args: { "p_type": Database["public"]['Enums']["legal_document_type"] }; Returns: string
                           },
"current_staff_role":
{ Args: Record<PropertyKey, never>; Returns: Database["public"]['Enums']["staff_role"]
                           },
"daily_exercise":
{ Args: { "p_child_id": string }; Returns: Json
                           },
"delete_account":
{ Args: { "p_confirmation"?: string,"p_parent_id": string,"p_pin"?: string }; Returns: string
                           },
"delete_child":
{ Args: { "p_child_id": string,"p_pin"?: string }; Returns: string
                           },
"delete_content":
{ Args: { "p_entity": string,"p_id": string }; Returns: undefined
                           },
"delete_demo_content":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"end_attempt_session":
{ Args: { "p_result"?: Json,"p_session_id": string }; Returns: undefined
                           },
"exercise_choices_consistent":
{ Args: { "p_content": Json,"p_correct_choice_id": string }; Returns: boolean
                           },
"exercise_is_blank":
{ Args: { "p_exercise_id": string }; Returns: boolean
                           },
"exercise_is_untouched":
{ Args: { "p_exercise_id": string }; Returns: boolean
                           },
"find_family":
{ Args: { "p_email": string }; Returns: Json
                           },
"finish_checkout":
{ Args: { "p_parent_id": string,"p_token": string }; Returns: boolean
                           },
"finish_stripe_cancellation":
{ Args: { "p_error"?: string,"p_reference": string }; Returns: undefined
                           },
"grant_staff_role":
{ Args: { "p_email": string,"p_role": Database["public"]['Enums']["staff_role"] }; Returns: string
                           },
"has_active_access":
{ Args: { "p_parent_id": string }; Returns: boolean
                           },
"has_fr":
{ Args: { "p_value": Json }; Returns: boolean
                           },
"has_verified_mfa_factor":
{ Args: Record<PropertyKey, never>; Returns: boolean
                           },
"icu_block_error":
{ Args: { "p_inner": string }; Returns: string
                           },
"icu_matching_brace":
{ Args: { "p_start": number,"p_text": string }; Returns: number
                           },
"icu_message_error":
{ Args: { "p_value": string }; Returns: string
                           },
"icu_placeholder_names":
{ Args: { "p_value": string }; Returns: (string)[]
                           },
"import_content":
{ Args: { "p_kind": string,"p_rows": Json,"p_update_existing"?: boolean }; Returns: Json
                           },
"is_known_timezone":
{ Args: { "p_name": string }; Returns: boolean
                           },
"is_reserved_test_email":
{ Args: { "p_email": string }; Returns: boolean
                           },
"is_staff":
{ Args: { "p_roles": (Database["public"]['Enums']["staff_role"])[] }; Returns: boolean
                           },
"last_placement":
{ Args: { "p_child_id": string }; Returns: Json
                           },
"maintenance_jobs":
{ Args: Record<PropertyKey, never>; Returns: {
              "active": boolean,"jobname": string,"schedule": string
            }[]
                           },
"mark_notifications_read":
{ Args: Record<PropertyKey, never>; Returns: number
                           },
"move_faq_item":
{ Args: { "p_direction": string,"p_id": string }; Returns: undefined
                           },
"my_access_is_open":
{ Args: Record<PropertyKey, never>; Returns: boolean
                           },
"my_resource_is_open":
{ Args: { "p_resource_id": string,"p_resource_type": string }; Returns: boolean
                           },
"notify_parent":
{ Args: { "p_kind": string,"p_parent_id": string,"p_payload"?: Json }; Returns: string
                           },
"paginate_body":
{ Args: { "p_body": string,"p_chars": number }; Returns: Json
                           },
"parent_opens_until":
{ Args: { "p_parent_id": string }; Returns: string
                           },
"parent_pin_state":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"practice_session_view":
{ Args: { "p_session_id": string }; Returns: Json
                           },
"project_subscription":
{ Args: { "p_parent_id": string }; Returns: undefined
                           },
"publish_legal_document":
{ Args: { "p_id": string }; Returns: string
                           },
"purge_admin_audit_log":
{ Args: Record<PropertyKey, never>; Returns: number
                           },
"purge_attempt_details":
{ Args: Record<PropertyKey, never>; Returns: number
                           },
"purge_content_revisions":
{ Args: Record<PropertyKey, never>; Returns: number
                           },
"purge_ui_string_revisions":
{ Args: Record<PropertyKey, never>; Returns: number
                           },
"push_avatar_message":
{ Args: { "p_child_id": string,"p_message_key": string,"p_params"?: Json }; Returns: string
                           },
"record_attempt":
{ Args: { "p_choice_id"?: string,"p_client_elapsed_ms"?: number,"p_exercise_id": string,"p_hints_used"?: number,"p_item_index"?: number,"p_outcome"?: Database["public"]['Enums']["attempt_outcome"],"p_session_id": string,"p_skip_if_unpublished"?: boolean }; Returns: Json
                           },
"record_audit":
{ Args: { "p_action": string,"p_details"?: Json,"p_entity_id": string,"p_entity_type": string }; Returns: undefined
                           },
"record_avatar_reply":
{ Args: { "p_choice": string,"p_message_id": string }; Returns: undefined
                           },
"record_consent":
{ Args: { "p_privacy_version": string,"p_terms_version": string }; Returns: string
                           },
"record_reading_progress":
{ Args: { "p_child_id": string,"p_lang"?: string,"p_page": number,"p_resource_id": string,"p_resource_type": string }; Returns: Json
                           },
"remember_device_timezone":
{ Args: { "p_timezone": string }; Returns: string
                           },
"report_missing_subscription":
{ Args: { "p_subscription_id": string }; Returns: undefined
                           },
"require_fresh_login":
{ Args: { "p_max_age_seconds"?: number }; Returns: undefined
                           },
"reset_parent_pin":
{ Args: { "p_new_pin": string }; Returns: string
                           },
"reset_test_family":
{ Args: { "p_parent_id": string }; Returns: Json
                           },
"resource_detail":
{ Args: { "p_lang"?: string,"p_resource_type": string,"p_slug": string }; Returns: Json
                           },
"resource_pages":
{ Args: { "p_lang"?: string,"p_resource_id": string,"p_resource_type": string }; Returns: Json
                           },
"restore_content_revision":
{ Args: { "p_entity_id": string,"p_entity_type": string,"p_revision": number }; Returns: Json
                           },
"resume_reading":
{ Args: { "p_child_id": string }; Returns: {
              "last_page": number,"pages_read": number,"pages_total": number,"resource_id": string,"resource_type": string,"slug": string,"subject_code": string,"title": Json
            }[]
                           },
"revoke_staff_role":
{ Args: { "p_user_id": string }; Returns: undefined
                           },
"session_can_finish":
{ Args: { "p_session_id": string }; Returns: boolean
                           },
"session_questions":
{ Args: { "p_session_id": string }; Returns: {
              "correct": boolean,"id": string,"rang": number,"settled": boolean,"skipped": boolean,"tries": number
            }[]
                           },
"set_child_avatar":
{ Args: { "p_avatar": Json,"p_child_id": string }; Returns: undefined
                           },
"set_parent_pin":
{ Args: { "p_current_pin"?: string,"p_new_pin": string }; Returns: string
                           },
"set_reading_preferences":
{ Args: { "p_child_id": string,"p_font"?: string,"p_letter"?: number,"p_line"?: number,"p_rate"?: number,"p_size"?: number,"p_theme"?: string }; Returns: Json
                           },
"set_test_time_offset":
{ Args: { "p_offset_seconds": number,"p_parent_id": string }; Returns: Json
                           },
"settled_exercise_answer":
{ Args: { "p_exercise_id": string,"p_item_index"?: number,"p_session_id": string }; Returns: string
                           },
"setup_test_family":
{ Args: { "p_children": Json,"p_display_name": string,"p_pin": string,"p_user_id": string }; Returns: Json
                           },
"simulation_is_enabled":
{ Args: Record<PropertyKey, never>; Returns: boolean
                           },
"simulation_state":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"staff_exercise_answer":
{ Args: { "p_exercise_id": string }; Returns: string
                           },
"staff_exercise_answers":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"staff_list":
{ Args: Record<PropertyKey, never>; Returns: {
              "email": string,"role": Database["public"]['Enums']["staff_role"],"since": string,"user_id": string
            }[]
                           },
"start_attempt_session":
{ Args: { "p_child_id": string,"p_kind": Database["public"]['Enums']["attempt_session_kind"],"p_level_code"?: string,"p_subject_code"?: string,"p_text_id"?: string }; Returns: string
                           },
"stripe_status_is_live":
{ Args: { "p_status": string }; Returns: boolean
                           },
"stripe_sync_ticket":
{ Args: Record<PropertyKey, never>; Returns: number
                           },
"subscription_opens_until":
{ Args: { "p_paid_until": string,"p_period_end": string,"p_refunded": boolean,"p_status": string }; Returns: string
                           },
"test_account_email_allowed":
{ Args: { "p_email": string }; Returns: boolean
                           },
"test_child_view":
{ Args: { "p_child_id": string }; Returns: Json
                           },
"test_families":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"ui_strings_missing":
{ Args: { "p_lang": string }; Returns: {
              "french": string,"key": string
            }[]
                           },
"validate_content_import":
{ Args: { "p_kind": string,"p_rows": Json,"p_update_existing"?: boolean }; Returns: Json
                           },
"verify_parent_pin":
{ Args: { "p_pin": string }; Returns: string
                           }
          }
          Enums: {
            "attempt_outcome": "answered"|"skipped"|"abandoned","attempt_session_kind": "placement"|"practice"|"review","billing_interval": "month"|"year","content_status": "draft"|"review"|"published"|"archived","exercise_type": "reformulation"|"comprehension"|"positioning","legal_document_type": "terms"|"privacy","school_cycle": "primaire"|"college"|"lycee","staff_role": "admin"|"editor"|"tutor"|"support","subscription_status": "trialing"|"active"|"past_due"|"canceled"|"incomplete"
          }
          CompositeTypes: {
            [_ in never]: never
          }
        }
}

type DatabaseWithoutInternals = Omit<Database, '__InternalSupabase'>

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
  ? (DefaultSchema["Tables"] & DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
      Row: infer R
    }
    ? R
    : never
  : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
  ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
      Insert: infer I
    }
    ? I
    : never
  : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
  ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
      Update: infer U
    }
    ? U
    : never
  : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never = never
> = DefaultSchemaEnumNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
  ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
  : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never = never
> = PublicCompositeTypeNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
  ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
  : never

export const Constants = {
  "public": {
          Enums: {
            "attempt_outcome": ["answered", "skipped", "abandoned"],"attempt_session_kind": ["placement", "practice", "review"],"billing_interval": ["month", "year"],"content_status": ["draft", "review", "published", "archived"],"exercise_type": ["reformulation", "comprehension", "positioning"],"legal_document_type": ["terms", "privacy"],"school_cycle": ["primaire", "college", "lycee"],"staff_role": ["admin", "editor", "tutor", "support"],"subscription_status": ["trialing", "active", "past_due", "canceled", "incomplete"]
          }
        }
} as const
