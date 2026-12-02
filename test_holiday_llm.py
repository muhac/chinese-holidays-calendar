"""holiday_llm 的单元测试"""

import os
import tempfile
import unittest
from unittest import mock

import openai

# holiday_llm builds its OpenAI client at import time, which needs a key
os.environ.setdefault("OPENAI_API_KEY", "test")

import holiday_llm  # pylint: disable=wrong-import-position

UNVERIFIED = """// automatically generated on 11/17/2026
//    and manually checked on DATA NOT VERIFIED
// source: https://example.com

元旦;2027.1.1-2027.1.3,                             //  1月1日（周五）至3日（周日）放假，共3天。
端午节;2027.6.9,                                    //  6月9日（周三）放假，共1天。"""

VERIFIED = """// automatically generated on 11/17/2025
//    and manually checked on 11/18/2025
// source: https://example.com

元旦;2026.1.1-2026.1.3                              //  1月1日（周四）至3日（周六）放假，共3天。"""


def reply(content: str) -> mock.Mock:
    """构造一个 chat completion 响应"""
    return mock.Mock(choices=[mock.Mock(message=mock.Mock(content=content))])


class HolidayLlmTest(unittest.TestCase):
    """LLM 出错时不能把数据标记为已处理"""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()  # pylint: disable=consider-using-with
        self.addCleanup(tmp.cleanup)
        os.mkdir(os.path.join(tmp.name, "data"))
        self.file = os.path.join(tmp.name, "data", "2027.txt")
        with open(self.file, "w", encoding="utf-8") as f_obj:
            f_obj.write(UNVERIFIED)

        cwd = os.getcwd()
        self.addCleanup(os.chdir, cwd)
        os.chdir(tmp.name)

        patcher = mock.patch.object(holiday_llm, "client")
        self.create = patcher.start().chat.completions.create
        self.addCleanup(patcher.stop)

    def read(self) -> str:
        """读取测试数据文件"""
        with open(self.file, encoding="utf-8") as f_obj:
            return f_obj.read()

    def test_valid_output_marks_file_as_processed(self):
        """全部成功时写入结果并改标记"""
        self.create.side_effect = [reply("元旦;2027.1.1-2027.1.3"), reply("端午节;2027.6.9")]

        holiday_llm.main()

        content = self.read()
        self.assertNotIn("DATA NOT VERIFIED", content)
        self.assertEqual(
            content.splitlines()[1], "//    and manually checked on // Processed by AI"
        )
        self.assertIn("元旦;2027.1.1-2027.1.3 ", content)
        self.assertIn("端午节;2027.6.9 ", content)
        self.assertIn("6月9日（周三）放假，共1天。", content)

    def test_api_error_fails_and_keeps_file(self):
        """API 出错时脚本失败, 文件保持未验证"""
        self.create.side_effect = openai.APIConnectionError(request=mock.MagicMock())

        with self.assertRaises(openai.APIError):
            holiday_llm.main()

        self.assertEqual(self.read(), UNVERIFIED)

    def test_invalid_output_fails_and_keeps_file(self):
        """任意一行结果无效时脚本失败, 文件保持未验证"""
        self.create.side_effect = [reply("元旦;2027.1.1-2027.1.3"), reply("抱歉, 我无法处理")]

        with self.assertRaises(ValueError):
            holiday_llm.main()

        self.assertEqual(self.read(), UNVERIFIED)

    def test_demo_api_error_fails(self):
        """没有待处理文件时, 示例请求出错也要让脚本失败"""
        with open(self.file, "w", encoding="utf-8") as f_obj:
            f_obj.write(VERIFIED)
        self.create.side_effect = openai.APIConnectionError(request=mock.MagicMock())

        with self.assertRaises(openai.APIError):
            holiday_llm.main()

        self.assertEqual(self.read(), VERIFIED)


if __name__ == "__main__":
    unittest.main()
