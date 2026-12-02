module CombatAwareness

public abstract class Training {

  public static func BonusPercent(tier: Int32) -> Int32 {
    switch tier {
      case 2: return 20;
      case 3:
      case 4: return 22;
      case 5: return 25;
    };
 
    return 0;
  }

  public static func RecoveryDuration(tier: Int32) -> Float {
    switch tier {
      case 2: return 0.60;
      case 3:
      case 4: return 0.55;
      case 5: return 0.50;
    }
 
    return 1.0;
  }

  public static func ReactionWindow() -> TweakDBID = t"CombatAwareness.InitiativeReactionWindow";
  
  public static func ReactionSeconds() -> Float = TweakDBInterface.GetFloat(t"CombatAwareness.ReactionDuration.value", 3.0);

  public static func CanStudy(npc: ref<NPCPuppet>, player: ref<GameObject>) -> Bool {
    if !IsDefined(npc) || !npc.IsActive() || !IsDefined(player) { 
      return false; 
    }

    let attitude: EAIAttitude = npc.GetAttitudeTowards(player);
    return Equals(attitude, EAIAttitude.AIA_Hostile) || (npc.IsAggressive() && NotEquals(attitude, EAIAttitude.AIA_Friendly));
  }

  public static func Record(slot: Int32, tier: Int32) -> TweakDBID {
    let id: TweakDBID = Training.BaseRecord(slot);
    if slot >= 2 {
      if tier == 2 { 
        return id + t"T2"; 
      };
      if tier == 3 || tier == 4 { 
        return id + t"T3"; 
      };
    };

    return id;
  }

  private static func BaseRecord(slot: Int32) -> TweakDBID {
    switch slot {
      case 0: return t"CombatAwareness.ThreatDetection";
      case 1: return t"CombatAwareness.InitiativeReaction";
      case 2: return t"CombatAwareness.PrecisionAttack";
      case 3: return t"CombatAwareness.SpotWeakness";
      case 4: return t"CombatAwareness.DamageDeflection";
      case 5: return t"CombatAwareness.FumbleRecovery";
      case 6: return t"CombatAwareness.PreparedScript";
    }
    
    return TDBID.None();
  }

  public static func Slot(id: TweakDBID) -> Int32 {
    switch id {
      case t"CombatAwareness.ThreatDetection": return 0;
      case t"CombatAwareness.InitiativeReaction": return 1;
      case t"CombatAwareness.InitiativeReactionWindow": return 1;
      case t"CombatAwareness.PrecisionAttackT2":
      case t"CombatAwareness.PrecisionAttackT3":
      case t"CombatAwareness.PrecisionAttack": return 2;
      case t"CombatAwareness.SpotWeaknessT2":
      case t"CombatAwareness.SpotWeaknessT3":
      case t"CombatAwareness.SpotWeakness": return 3;
      case t"CombatAwareness.DamageDeflectionT2":
      case t"CombatAwareness.DamageDeflectionT3":
      case t"CombatAwareness.DamageDeflection": return 4;
      case t"CombatAwareness.FumbleRecoveryT3":
      case t"CombatAwareness.FumbleRecoveryT2":
      case t"CombatAwareness.FumbleRecovery": return 5;
      case t"CombatAwareness.PreparedScriptT2":
      case t"CombatAwareness.PreparedScriptT3":
      case t"CombatAwareness.PreparedScript": return 6;
    };

    return -1;
  }

  public static func Cost(slot: Int32) -> Int32 {
    if slot < 2 { return 1; };
    if slot == 2 { return 3; };
    return 2;
  }

  // current scale: uncommon and rare - 4, epic - 5, legendary - 6
  public static func Budget(tier: Int32) -> Int32 {
    switch tier {
      case 2:
      case 3: return 4;
      case 4: return 5;
      case 5: return 6;
    };

    return 0;
  }

  // seven sectors, each one is pow(2, n)
  public static func Bit(slot: Int32) -> Int32 {
    switch slot {
      case 0: return 1;
      case 1: return 2;
      case 2: return 4;
      case 3: return 8;
      case 4: return 16;
      case 5: return 32;
      case 6: return 64;
    };

    return 0;
  }


  public static func Total(mask: Int32) -> Int32 {
    let i = 0;
    let total = 0;
    while i < 7 {
      if (mask & (Training.Bit(i))) != 0 { 
        total += Training.Cost(i); 
      }

      i += 1;
    };

    return total;
  }
}
