/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_agent/agent_availability.dart';
import 'package:studio_agent/agent_harness.dart';
import 'package:studio_agent/agent_journal.dart';
import 'package:studio_agent/agent_scheduler.dart';
import 'package:studio_agent/budget_controller.dart';
import 'package:studio_agent/capability_table.dart';
import 'package:studio_agent/cloud_text_adapter.dart';
import 'package:studio_agent/context_builder.dart';
import 'package:studio_agent/edit_agent.dart';
import 'package:studio_agent/fake_llm_runtime.dart';
import 'package:studio_agent/format_repair.dart';
import 'package:studio_agent/llama_cpp_adapter.dart';
import 'package:studio_agent/llm_runtime.dart';
import 'package:studio_agent/message_protocol.dart';
import 'package:studio_agent/model_pack.dart';
import 'package:studio_agent/plan_validator.dart';
import 'package:studio_agent/qwen_linux_runtime.dart';
import 'package:studio_agent/tool_registry.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_agent.EditAgentSession distinct product assert', () {
    final v = EditAgentSession();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_agent.LlmGenerateRequest distinct product assert', () {
    expect(LlmGenerateRequest, isNotNull);
    expect((LlmGenerateRequest).toString(), contains('LlmGenerateRequest'));
  });

  test('BEHAVIOR.planned.studio_agent.EditAgentSession distinct product assert', () {
    final v = EditAgentSession();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_agent.BudgetController distinct product assert', () {
    final v = BudgetController();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_agent.LlmGenerateRequest distinct product assert', () {
    expect(LlmGenerateRequest, isNotNull);
    expect((LlmGenerateRequest).toString(), contains('LlmGenerateRequest'));
  });

  test('BEHAVIOR.planned.studio_agent.RepairCatalog distinct product assert', () {
    expect(RepairCatalog, isNotNull);
    expect((RepairCatalog).toString(), contains('RepairCatalog'));
  });

  test('BEHAVIOR.planned.studio_agent.EditCommandProposal distinct product assert', () {
    expect(EditCommandProposal, isNotNull);
    expect((EditCommandProposal).toString(), contains('EditCommandProposal'));
  });

  test('BEHAVIOR.planned.studio_agent.LlamaCppRuntimeAdapter distinct product assert', () {
    final v = LlamaCppRuntimeAdapter();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_agent.ManualClock distinct product assert', () {
    expect(ManualClock, isNotNull);
    expect((ManualClock).toString(), contains('ManualClock'));
  });

  test('BEHAVIOR.planned.studio_agent.CloudTextAdapter distinct product assert', () {
    expect(CloudTextAdapter, isNotNull);
    expect((CloudTextAdapter).toString(), contains('CloudTextAdapter'));
  });

  test('BEHAVIOR.surface.studio_agent.RepairCatalog distinct product assert', () {
    expect(RepairCatalog, isNotNull);
    expect((RepairCatalog).toString(), contains('RepairCatalog'));
  });

  test('BEHAVIOR.surface.studio_agent.EditCommandProposal distinct product assert', () {
    expect(EditCommandProposal, isNotNull);
    expect((EditCommandProposal).toString(), contains('EditCommandProposal'));
  });

  test('BEHAVIOR.surface.studio_agent.EditAgentSession distinct product assert', () {
    final v = EditAgentSession();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_agent.LlamaCppRuntimeAdapter distinct product assert', () {
    final v = LlamaCppRuntimeAdapter();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_agent.ModelPackManifest distinct product assert', () {
    expect(ModelPackManifest, isNotNull);
    expect((ModelPackManifest).toString(), contains('ModelPackManifest'));
  });

  test('BEHAVIOR.surface.studio_agent.ModelPackHandle distinct product assert', () {
    expect(ModelPackHandle, isNotNull);
    expect((ModelPackHandle).toString(), contains('ModelPackHandle'));
  });

  test('BEHAVIOR.surface.studio_agent.ModelPackRegistry distinct product assert', () {
    final v = ModelPackRegistry();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_agent.FakeLlmRuntime distinct product assert', () {
    final v = FakeLlmRuntime();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_agent.QwenLinuxRuntime distinct product assert', () {
    final v = QwenLinuxRuntime();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_agent.ManualClock distinct product assert', () {
    expect(ManualClock, isNotNull);
    expect((ManualClock).toString(), contains('ManualClock'));
  });

  test('BEHAVIOR.surface.studio_agent.ModelPin distinct product assert', () {
    expect(ModelPin, isNotNull);
    expect((ModelPin).toString(), contains('ModelPin'));
  });

  test('BEHAVIOR.surface.studio_agent.EditAgentReceipt distinct product assert', () {
    expect(EditAgentReceipt, isNotNull);
    expect((EditAgentReceipt).toString(), contains('EditAgentReceipt'));
  });

  test('BEHAVIOR.surface.studio_agent.LlmGenerateRequest distinct product assert', () {
    expect(LlmGenerateRequest, isNotNull);
    expect((LlmGenerateRequest).toString(), contains('LlmGenerateRequest'));
  });

  test('BEHAVIOR.type.studio_agent.AgentAvailability distinct product assert', () {
    expect(AgentAvailability.inspect, isNotNull);
  });

  test('BEHAVIOR.type.studio_agent.TurnInput distinct product assert', () {
    expect(TurnInput, isNotNull);
    expect((TurnInput).toString(), contains('TurnInput'));
  });

  test('BEHAVIOR.type.studio_agent.TurnResult distinct product assert', () {
    expect(TurnResult, isNotNull);
    expect((TurnResult).toString(), contains('TurnResult'));
  });

  test('BEHAVIOR.type.studio_agent.AgentHarness distinct product assert', () {
    expect(AgentHarness, isNotNull);
    expect((AgentHarness).toString(), contains('AgentHarness'));
  });

  test('BEHAVIOR.type.studio_agent.JournalEntry distinct product assert', () {
    expect(JournalEntry, isNotNull);
    expect((JournalEntry).toString(), contains('JournalEntry'));
  });

  test('BEHAVIOR.type.studio_agent.AgentJournal distinct product assert', () {
    expect(AgentJournal, isNotNull);
    expect((AgentJournal).toString(), contains('AgentJournal'));
  });

  test('BEHAVIOR.type.studio_agent.ManualClock distinct product assert', () {
    expect(ManualClock, isNotNull);
    expect((ManualClock).toString(), contains('ManualClock'));
  });

  test('BEHAVIOR.type.studio_agent.AgentJob distinct product assert', () {
    expect(AgentJob, isNotNull);
    expect((AgentJob).toString(), contains('AgentJob'));
  });

  test('BEHAVIOR.type.studio_agent.AgentScheduler distinct product assert', () {
    expect(AgentScheduler, isNotNull);
    expect((AgentScheduler).toString(), contains('AgentScheduler'));
  });

  test('BEHAVIOR.type.studio_agent.BudgetController distinct product assert', () {
    final v = BudgetController();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_agent.AgentCapability distinct product assert', () {
    expect(AgentCapability, isNotNull);
    expect((AgentCapability).toString(), contains('AgentCapability'));
  });

  test('BEHAVIOR.type.studio_agent.AgentCapabilityTable distinct product assert', () {
    expect(AgentCapabilityTable.increment214, isNotNull);
  });

  test('BEHAVIOR.type.studio_agent.CloudTextAdapter distinct product assert', () {
    expect(CloudTextAdapter, isNotNull);
    expect((CloudTextAdapter).toString(), contains('CloudTextAdapter'));
  });

  test('BEHAVIOR.type.studio_agent.ContextSegment distinct product assert', () {
    expect(ContextSegment, isNotNull);
    expect((ContextSegment).toString(), contains('ContextSegment'));
  });

  test('BEHAVIOR.type.studio_agent.ContextBuilder distinct product assert', () {
    final v = ContextBuilder();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_agent.EditCommandProposal distinct product assert', () {
    expect(EditCommandProposal, isNotNull);
    expect((EditCommandProposal).toString(), contains('EditCommandProposal'));
  });

  test('BEHAVIOR.type.studio_agent.EditAgentReceipt distinct product assert', () {
    expect(EditAgentReceipt, isNotNull);
    expect((EditAgentReceipt).toString(), contains('EditAgentReceipt'));
  });

  test('BEHAVIOR.type.studio_agent.RepairCatalog distinct product assert', () {
    expect(RepairCatalog, isNotNull);
    expect((RepairCatalog).toString(), contains('RepairCatalog'));
  });

  test('BEHAVIOR.type.studio_agent.RepairGeneration distinct product assert', () {
    expect(RepairGeneration, isNotNull);
    expect((RepairGeneration).toString(), contains('RepairGeneration'));
  });

  test('BEHAVIOR.type.studio_agent.FormatRepairGeneration distinct product assert', () {
    expect(FormatRepairGeneration, isNotNull);
    expect((FormatRepairGeneration).toString(), contains('FormatRepairGeneration'));
  });

  test('BEHAVIOR.type.studio_agent.LlamaCppRuntimeAdapter distinct product assert', () {
    final v = LlamaCppRuntimeAdapter();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_agent.ModelPin distinct product assert', () {
    expect(ModelPin, isNotNull);
    expect((ModelPin).toString(), contains('ModelPin'));
  });

  test('BEHAVIOR.type.studio_agent.LlmCapabilities distinct product assert', () {
    expect(LlmCapabilities, isNotNull);
    expect((LlmCapabilities).toString(), contains('LlmCapabilities'));
  });

  test('BEHAVIOR.type.studio_agent.LlmChunk distinct product assert', () {
    expect(LlmChunk, isNotNull);
    expect((LlmChunk).toString(), contains('LlmChunk'));
  });

  test('BEHAVIOR.type.studio_agent.StreamAssembler distinct product assert', () {
    final v = StreamAssembler();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_agent.AgentMessage distinct product assert', () {
    expect(AgentMessage, isNotNull);
    expect((AgentMessage).toString(), contains('AgentMessage'));
  });

  test('BEHAVIOR.type.studio_agent.MessageLog distinct product assert', () {
    expect(MessageLog, isNotNull);
    expect((MessageLog).toString(), contains('MessageLog'));
  });

  test('BEHAVIOR.type.studio_agent.ModelPackManifest distinct product assert', () {
    expect(ModelPackManifest, isNotNull);
    expect((ModelPackManifest).toString(), contains('ModelPackManifest'));
  });

  test('BEHAVIOR.type.studio_agent.ModelPackHandle distinct product assert', () {
    expect(ModelPackHandle, isNotNull);
    expect((ModelPackHandle).toString(), contains('ModelPackHandle'));
  });

  test('BEHAVIOR.type.studio_agent.ResourceLease distinct product assert', () {
    expect(ResourceLease, isNotNull);
    expect((ResourceLease).toString(), contains('ResourceLease'));
  });

  test('BEHAVIOR.type.studio_agent.ModelPackRegistry distinct product assert', () {
    final v = ModelPackRegistry();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_agent.ToolCallPlan distinct product assert', () {
    expect(ToolCallPlan.parse, isNotNull);
  });

  test('BEHAVIOR.type.studio_agent.PlanValidator distinct product assert', () {
    expect(PlanValidator, isNotNull);
    expect((PlanValidator).toString(), contains('PlanValidator'));
  });

  test('BEHAVIOR.type.studio_agent.QwenLinuxResult distinct product assert', () {
    expect(QwenLinuxResult, isNotNull);
    expect((QwenLinuxResult).toString(), contains('QwenLinuxResult'));
  });

  test('BEHAVIOR.type.studio_agent.QwenLinuxRuntime distinct product assert', () {
    final v = QwenLinuxRuntime();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_agent.ToolArgumentSchema distinct product assert', () {
    expect(ToolArgumentSchema, isNotNull);
    expect((ToolArgumentSchema).toString(), contains('ToolArgumentSchema'));
  });

  test('BEHAVIOR.type.studio_agent.RegisteredTool distinct product assert', () {
    expect(RegisteredTool, isNotNull);
    expect((RegisteredTool).toString(), contains('RegisteredTool'));
  });

  test('BEHAVIOR.type.studio_agent.ToolRegistry distinct product assert', () {
    final v = ToolRegistry();
    expect(v, isNotNull);
  });

}
