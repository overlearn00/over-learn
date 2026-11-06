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
                },"badges": {
                  Row: {
                    "code": string,"description": NonNullable<Json>,"icon_name": string,"label": NonNullable<Json>,"sort_order": number,"status": Database["public"]['Enums']["content_status"]
                  }
                  ComputedFields: never
                  Insert: {
                    "code": string,"description": NonNullable<Json>,"icon_name": string,"label": NonNullable<Json>,"sort_order"?: number,"status"?: Database["public"]['Enums']["content_status"]
                  }
                  Update: {
                    "code"?: string,"description"?: NonNullable<Json>,"icon_name"?: string,"label"?: NonNullable<Json>,"sort_order"?: number,"status"?: Database["public"]['Enums']["content_status"]
                  }
                  Relationships: [
                    
                  ]
                },"children": {
                  Row: {
                    "created_at": string,"first_name": string,"id": string,"level_code": string,"parent_id": string
                  }
                  ComputedFields: never
                  Insert: {
                    "created_at"?: string,"first_name": string,"id"?: string,"level_code": string,"parent_id": string
                  }
                  Update: {
                    "created_at"?: string,"first_name"?: string,"id"?: string,"level_code"?: string,"parent_id"?: string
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
                },"exercises": {
                  Row: {
                    "choices": NonNullable<Json>,"correct_choice_id": string,"created_at": string,"created_by": string | null,"explanation": NonNullable<Json>,"id": string,"level_code": string,"prompt": NonNullable<Json>,"status": Database["public"]['Enums']["content_status"],"subject_code": string,"text_id": string | null,"type": Database["public"]['Enums']["exercise_type"],"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "choices": NonNullable<Json>,"correct_choice_id": string,"created_at"?: string,"created_by"?: string | null,"explanation": NonNullable<Json>,"id"?: string,"level_code": string,"prompt": NonNullable<Json>,"status"?: Database["public"]['Enums']["content_status"],"subject_code": string,"text_id"?: string | null,"type": Database["public"]['Enums']["exercise_type"],"updated_at"?: string
                  }
                  Update: {
                    "choices"?: NonNullable<Json>,"correct_choice_id"?: string,"created_at"?: string,"created_by"?: string | null,"explanation"?: NonNullable<Json>,"id"?: string,"level_code"?: string,"prompt"?: NonNullable<Json>,"status"?: Database["public"]['Enums']["content_status"],"subject_code"?: string,"text_id"?: string | null,"type"?: Database["public"]['Enums']["exercise_type"],"updated_at"?: string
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
                },"parents": {
                  Row: {
                    "created_at": string,"display_name": string | null,"id": string,"is_test_account": boolean,"locale": string
                  }
                  ComputedFields: never
                  Insert: {
                    "created_at"?: string,"display_name"?: string | null,"id": string,"is_test_account"?: boolean,"locale"?: string
                  }
                  Update: {
                    "created_at"?: string,"display_name"?: string | null,"id"?: string,"is_test_account"?: boolean,"locale"?: string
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
                },"subjects": {
                  Row: {
                    "code": string,"is_active": boolean,"label": NonNullable<Json>,"sort_order": number
                  }
                  ComputedFields: never
                  Insert: {
                    "code": string,"is_active"?: boolean,"label": NonNullable<Json>,"sort_order"?: number
                  }
                  Update: {
                    "code"?: string,"is_active"?: boolean,"label"?: NonNullable<Json>,"sort_order"?: number
                  }
                  Relationships: [
                    
                  ]
                },"texts": {
                  Row: {
                    "body": NonNullable<Json>,"created_at": string,"created_by": string | null,"id": string,"level_code": string,"slug": string,"status": Database["public"]['Enums']["content_status"],"subject_code": string,"theme": string,"title": NonNullable<Json>,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "body": NonNullable<Json>,"created_at"?: string,"created_by"?: string | null,"id"?: string,"level_code": string,"slug": string,"status"?: Database["public"]['Enums']["content_status"],"subject_code": string,"theme": string,"title": NonNullable<Json>,"updated_at"?: string
                  }
                  Update: {
                    "body"?: NonNullable<Json>,"created_at"?: string,"created_by"?: string | null,"id"?: string,"level_code"?: string,"slug"?: string,"status"?: Database["public"]['Enums']["content_status"],"subject_code"?: string,"theme"?: string,"title"?: NonNullable<Json>,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "texts_level_code_fkey"
      columns: ["level_code"]
isOneToOne: false
      referencedRelation: "school_levels"
      referencedColumns: ["code"]
    },{
      foreignKeyName: "texts_subject_code_fkey"
      columns: ["subject_code"]
isOneToOne: false
      referencedRelation: "subjects"
      referencedColumns: ["code"]
    }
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
            "app_now":
{ Args: { "p_parent_id"?: string }; Returns: string
                           },
"choices_contain_id":
{ Args: { "p_choices": Json,"p_id": string }; Returns: boolean
                           },
"current_staff_role":
{ Args: Record<PropertyKey, never>; Returns: Database["public"]['Enums']["staff_role"]
                           },
"delete_account":
{ Args: { "p_parent_id": string }; Returns: undefined
                           },
"has_fr":
{ Args: { "p_value": Json }; Returns: boolean
                           },
"is_staff":
{ Args: { "p_roles": (Database["public"]['Enums']["staff_role"])[] }; Returns: boolean
                           }
          }
          Enums: {
            "content_status": "draft"|"review"|"published","exercise_type": "reformulation"|"comprehension"|"positioning","school_cycle": "primaire"|"college"|"lycee","staff_role": "admin"|"editor"|"tutor"|"support"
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
            "content_status": ["draft", "review", "published"],"exercise_type": ["reformulation", "comprehension", "positioning"],"school_cycle": ["primaire", "college", "lycee"],"staff_role": ["admin", "editor", "tutor", "support"]
          }
        }
} as const
